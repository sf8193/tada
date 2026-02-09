import Foundation
import AuthenticationServices
import CryptoKit
import SwiftData

enum GmailError: LocalizedError {
    case noClientId
    case notSignedIn
    case authFailed
    case tokenExpired

    var errorDescription: String? {
        switch self {
        case .noClientId: return "No Google Client ID. Add one in Settings."
        case .notSignedIn: return "Not signed in to Gmail."
        case .authFailed: return "Gmail authentication failed."
        case .tokenExpired: return "Gmail session expired. Please sign in again."
        }
    }
}

class GmailService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GmailService()

    // TODO: Replace with your iOS OAuth Client ID from Google Cloud Console
    // 1. Go to console.cloud.google.com → create project
    // 2. Enable Gmail API
    // 3. Create OAuth consent screen (external, add gmail.readonly scope)
    // 4. Create credentials → OAuth client ID → iOS → bundle ID: com.focusdo.app
    // 5. Paste the client ID below
    static let googleClientId = "729965159571-op4ouftj5apkpk6j0stvkbuudapidsjq.apps.googleusercontent.com"

    private var authSession: ASWebAuthenticationSession?

    var isSignedIn: Bool {
        KeychainService.get(key: KeychainService.googleAccessToken) != nil
    }

    var isConfigured: Bool {
        !GmailService.googleClientId.hasPrefix("YOUR_")
    }

    // MARK: - OAuth Sign In

    @MainActor
    func signIn() async throws {
        guard isConfigured else {
            throw GmailError.noClientId
        }
        let clientId = GmailService.googleClientId

        let codeVerifier = generateCodeVerifier()
        let codeChallenge = generateCodeChallenge(from: codeVerifier)
        let redirectURI = buildRedirectURI(clientId: clientId)
        let callbackScheme = buildCallbackScheme(clientId: clientId)
        let scope = "https://www.googleapis.com/auth/gmail.modify"

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]

        let authURL = components.url!

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: authURL, callbackURLScheme: callbackScheme) { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: error ?? GmailError.authFailed)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.authSession = session
            session.start()
        }
        self.authSession = nil

        guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GmailError.authFailed
        }

        try await exchangeCodeForTokens(code: code, clientId: clientId, redirectURI: redirectURI, codeVerifier: codeVerifier)
    }

    func signOut() {
        KeychainService.delete(key: KeychainService.googleAccessToken)
        KeychainService.delete(key: KeychainService.googleRefreshToken)
        KeychainService.delete(key: KeychainService.gmailLastScan)
    }

    func resetScanHistory() {
        KeychainService.delete(key: KeychainService.gmailLastScan)
    }

    // MARK: - Gmail API

    struct EmailDetail {
        let gmailId: String
        let threadId: String
        let subject: String
        let sender: String
        let senderName: String
        let snippet: String
        let date: Date
    }

    func fetchRecentEmails(onProgress: ((Int, Int) -> Void)? = nil) async throws -> [EmailDetail] {
        let token = try await getValidAccessToken()

        let lastScan = KeychainService.get(key: KeychainService.gmailLastScan) ?? ""
        let query = lastScan.isEmpty ? "is:inbox" : "is:inbox after:\(lastScan)"

        var listComponents = URLComponents(string: "https://gmail.googleapis.com/gmail/v1/users/me/messages")!
        listComponents.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: "20"),
        ]

        var listReq = URLRequest(url: listComponents.url!)
        listReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (listData, _) = try await URLSession.shared.data(for: listReq)
        guard let listJson = try? JSONSerialization.jsonObject(with: listData) as? [String: Any],
              let messages = listJson["messages"] as? [[String: Any]] else {
            return []
        }

        let messageIds = messages.prefix(20).compactMap { $0["id"] as? String }
        let total = messageIds.count

        // Fetch message details in parallel (batches of 10)
        var emails: [EmailDetail] = []
        for batchStart in stride(from: 0, to: messageIds.count, by: 10) {
            let batchEnd = min(batchStart + 10, messageIds.count)
            let batch = Array(messageIds[batchStart..<batchEnd])

            let batchResults = await withTaskGroup(of: EmailDetail?.self, returning: [EmailDetail].self) { group in
                for msgId in batch {
                    group.addTask {
                        await self.fetchMessageDetail(msgId: msgId, token: token)
                    }
                }
                var results: [EmailDetail] = []
                for await result in group {
                    if let detail = result { results.append(detail) }
                }
                return results
            }

            emails.append(contentsOf: batchResults)
            await MainActor.run { onProgress?(emails.count, total) }
        }

        // Sort by date descending (newest first)
        emails.sort { $0.date > $1.date }
        return emails
    }

    private func fetchMessageDetail(msgId: String, token: String) async -> EmailDetail? {
        let msgURL = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/messages/\(msgId)?format=metadata&metadataHeaders=Subject&metadataHeaders=From")!
        var msgReq = URLRequest(url: msgURL)
        msgReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        guard let (msgData, _) = try? await URLSession.shared.data(for: msgReq),
              let msgJson = try? JSONSerialization.jsonObject(with: msgData) as? [String: Any] else { return nil }

        let snippet = msgJson["snippet"] as? String ?? ""
        let threadId = msgJson["threadId"] as? String ?? msgId
        let internalDate = msgJson["internalDate"] as? String ?? "0"
        let date = Date(timeIntervalSince1970: (Double(internalDate) ?? 0) / 1000)

        var subject = ""
        var from = ""

        if let payload = msgJson["payload"] as? [String: Any],
           let headers = payload["headers"] as? [[String: String]] {
            for header in headers {
                if header["name"] == "Subject" { subject = header["value"] ?? "" }
                if header["name"] == "From" { from = header["value"] ?? "" }
            }
        }

        return EmailDetail(
            gmailId: msgId,
            threadId: threadId,
            subject: subject,
            sender: from,
            senderName: Self.extractName(from: from),
            snippet: snippet,
            date: date
        )
    }

    static func extractName(from sender: String) -> String {
        // "John Doe <john@example.com>" → "John Doe"
        if let angleBracket = sender.firstIndex(of: "<") {
            let name = sender[sender.startIndex..<angleBracket].trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { return String(name) }
        }
        return sender
    }

    func trashEmail(gmailId: String) async throws {
        let token = try await getValidAccessToken()
        let url = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/messages/\(gmailId)/trash")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (_, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw GmailError.authFailed
        }
    }

    func sendReply(to: String, subject: String, body: String, threadId: String, inReplyToMessageId: String) async throws {
        let token = try await getValidAccessToken()

        let replySubject = subject.hasPrefix("Re: ") ? subject : "Re: \(subject)"
        let raw = [
            "To: \(to)",
            "Subject: \(replySubject)",
            "In-Reply-To: \(inReplyToMessageId)",
            "References: \(inReplyToMessageId)",
            "Content-Type: text/plain; charset=utf-8",
            "",
            body
        ].joined(separator: "\r\n")

        guard let rawData = raw.data(using: .utf8) else { throw GmailError.authFailed }
        let base64url = rawData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        let url = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/messages/send")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let payload: [String: Any] = ["raw": base64url, "threadId": threadId]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            let msg = String(data: data, encoding: .utf8) ?? "Failed to send"
            throw AIError.networkError(msg)
        }
    }

    func markScanComplete() {
        saveScanTime()
    }

    // MARK: - Dedup

    func clearScannedEmails() {
        guard let ctx = TaskStore.shared.modelContext else { return }
        let descriptor = FetchDescriptor<EmailScanItem>()
        let all = (try? ctx.fetch(descriptor)) ?? []
        for item in all { ctx.delete(item) }
        try? ctx.save()
    }

    func alreadyScannedIds() -> Set<String> {
        guard let ctx = TaskStore.shared.modelContext else { return [] }
        let descriptor = FetchDescriptor<EmailScanItem>()
        let all = (try? ctx.fetch(descriptor)) ?? []
        return Set(all.map { $0.gmailId })
    }

    func saveScannedEmail(gmailId: String, subject: String, sender: String, snippet: String, priority: Int, suggestedAction: String?, needsResponse: Bool, taskId: String?) {
        let item = EmailScanItem(gmailId: gmailId, subject: subject, sender: sender, snippet: snippet)
        item.aiPriority = priority
        item.aiSuggestedAction = suggestedAction
        item.needsResponse = needsResponse
        item.createdTaskId = taskId
        TaskStore.shared.modelContext?.insert(item)
        try? TaskStore.shared.modelContext?.save()
    }

    // MARK: - Token Management

    private func getValidAccessToken() async throws -> String {
        guard let token = KeychainService.get(key: KeychainService.googleAccessToken) else {
            throw GmailError.notSignedIn
        }

        let testURL = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/profile")!
        var testReq = URLRequest(url: testURL)
        testReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: testReq)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            return try await refreshAccessToken()
        }

        return token
    }

    private func refreshAccessToken() async throws -> String {
        guard let refreshToken = KeychainService.get(key: KeychainService.googleRefreshToken) else {
            throw GmailError.tokenExpired
        }

        let url = URL(string: "https://oauth2.googleapis.com/token")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "content-type")

        let body = "client_id=\(GmailService.googleClientId)&refresh_token=\(refreshToken)&grant_type=refresh_token"
        req.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let newToken = json["access_token"] as? String else {
            throw GmailError.tokenExpired
        }

        KeychainService.save(key: KeychainService.googleAccessToken, value: newToken)
        return newToken
    }

    private func exchangeCodeForTokens(code: String, clientId: String, redirectURI: String, codeVerifier: String) async throws {
        let url = URL(string: "https://oauth2.googleapis.com/token")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "content-type")

        let params = [
            "code=\(code)",
            "client_id=\(clientId)",
            "redirect_uri=\(redirectURI)",
            "grant_type=authorization_code",
            "code_verifier=\(codeVerifier)",
        ].joined(separator: "&")
        req.httpBody = params.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accessToken = json["access_token"] as? String else {
            throw GmailError.authFailed
        }

        KeychainService.save(key: KeychainService.googleAccessToken, value: accessToken)
        if let refreshToken = json["refresh_token"] as? String {
            KeychainService.save(key: KeychainService.googleRefreshToken, value: refreshToken)
        }
    }

    // MARK: - PKCE

    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func generateCodeChallenge(from verifier: String) -> String {
        let data = Data(verifier.utf8)
        let hash = SHA256.hash(data: data)
        return Data(hash).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: - Helpers

    private func buildRedirectURI(clientId: String) -> String {
        return "\(buildCallbackScheme(clientId: clientId)):/oauthredirect"
    }

    private func buildCallbackScheme(clientId: String) -> String {
        let parts = clientId.components(separatedBy: ".")
        return parts.reversed().joined(separator: ".")
    }

    private func saveScanTime() {
        let epoch = Int(Date().timeIntervalSince1970)
        KeychainService.save(key: KeychainService.gmailLastScan, value: String(epoch))
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first ?? ASPresentationAnchor()
    }
}
