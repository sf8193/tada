import Foundation

struct EmailReplyDraft {
    let emailIndex: Int
    let needsReply: Bool
    let replyText: String?
    let reason: String
}

enum AIError: LocalizedError {
    case noAPIKey
    case parseError
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "No API key set. Add one in Settings."
        case .parseError: return "Failed to parse AI response."
        case .networkError(let msg): return msg
        }
    }
}

actor AIService {
    static let shared = AIService()

    // MARK: - Split Task

    func splitTask(title: String, notes: String?) async throws -> [(title: String, minutes: Int)] {
        let notesPart = notes.map { "\nNotes: \($0)" } ?? ""
        let prompt = """
        Break this task into 2-5 small, concrete subtasks. Each should take under 30 minutes.

        Task: \(title)\(notesPart)

        Respond with ONLY a JSON array, no other text:
        [{"title": "subtask description", "estimatedMinutes": 15}]
        """
        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let t = dict["title"] as? String,
                  let m = dict["estimatedMinutes"] as? Int else { return nil }
            return (title: t, minutes: m)
        }
    }

    // MARK: - Brain Dump

    func organizeBrainDump(text: String) async throws -> [(title: String, notes: String?, priority: Int, minutes: Int, deadline: String?)] {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let today = df.string(from: Date())

        let prompt = """
        You are a task organizer for someone with ADHD. Take this brain dump and turn it into clear, actionable tasks.

        Today's date: \(today)

        Brain dump:
        \(text)

        For each task:
        - Clear, specific title (action verb + object)
        - Notes with extra context from the dump (null if none)
        - Priority: 1=urgent, 2=high, 3=medium, 4=low
        - Estimated minutes (realistic, round to 5)
        - Deadline as "YYYY-MM-DD" if mentioned or implied, null otherwise

        Respond with ONLY a JSON array, no other text:
        [{"title":"...", "notes":null, "priority":3, "estimatedMinutes":15, "deadline":null}]
        """
        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let t = dict["title"] as? String,
                  let p = dict["priority"] as? Int,
                  let m = dict["estimatedMinutes"] as? Int else { return nil }
            return (
                title: t,
                notes: dict["notes"] as? String,
                priority: p,
                minutes: m,
                deadline: dict["deadline"] as? String
            )
        }
    }

    // MARK: - Analyze Emails

    func analyzeEmails(_ emails: [(subject: String, sender: String, snippet: String)]) async throws -> [(index: Int, needsAction: Bool, suggestedAction: String?, priority: Int)] {
        let emailList = emails.enumerated().map { i, e in
            "[\(i)] From: \(e.sender)\nSubject: \(e.subject)\nPreview: \(e.snippet)"
        }.joined(separator: "\n\n")

        let prompt = """
        Analyze these emails and determine which ones need action (reply, follow up, schedule, etc.).

        \(emailList)

        For each email, determine:
        - index: the email number
        - needsAction: true if the person needs to do something
        - suggestedAction: brief description of what to do (null if no action)
        - priority: 1=urgent, 2=high, 3=medium, 4=low

        Skip newsletters, promotions, and automated notifications (needsAction: false).

        Respond with ONLY a JSON array, no other text:
        [{"index": 0, "needsAction": true, "suggestedAction": "Reply to confirm meeting", "priority": 2}]
        """
        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let idx = dict["index"] as? Int,
                  let needs = dict["needsAction"] as? Bool else { return nil }
            return (
                index: idx,
                needsAction: needs,
                suggestedAction: dict["suggestedAction"] as? String,
                priority: (dict["priority"] as? Int) ?? 3
            )
        }
    }

    // MARK: - Email Reply Drafts

    func generateEmailReplies(
        emails: [(subject: String, sender: String, senderName: String, snippet: String)],
        existingMemories: [UserMemory] = []
    ) async throws -> [EmailReplyDraft] {
        let emailList = emails.enumerated().map { i, e in
            "[\(i)] From: \(e.senderName) <\(e.sender)>\nSubject: \(e.subject)\nPreview: \(e.snippet)"
        }.joined(separator: "\n\n")

        let emailMemories = existingMemories.filter {
            $0.category == "email_style" || $0.category == "email_tone" || $0.category == "preference"
        }
        let memoryList = emailMemories.prefix(10).map { "- \($0.content)" }.joined(separator: "\n")

        let prompt = """
        You are drafting email replies on behalf of the user. Be concise, professional, and friendly.
        \(memoryList.isEmpty ? "" : "\nIMPORTANT - Things I know about how this user writes emails:\n\(memoryList)\nMatch their style closely.\n")
        These emails were flagged as needing action during triage:

        \(emailList)

        For each email:
        - Decide if it actually needs a reply (some just need a task, not a reply)
        - If it needs a reply, draft a short, natural response (2-4 sentences max)
        - Include a brief reason for your decision

        Respond with ONLY a JSON array, no other text:
        [{"emailIndex": 0, "needsReply": true, "replyText": "Hi, thanks for reaching out...", "reason": "Confirming meeting time"}]

        For emails that don't need a reply, set needsReply to false and replyText to null.
        """

        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let idx = dict["emailIndex"] as? Int,
                  let needs = dict["needsReply"] as? Bool,
                  let reason = dict["reason"] as? String else { return nil }
            return EmailReplyDraft(
                emailIndex: idx,
                needsReply: needs,
                replyText: dict["replyText"] as? String,
                reason: reason
            )
        }
    }

    func learnFromEmailEdit(
        originalDraft: String,
        userVersion: String,
        emailSubject: String,
        emailSender: String
    ) async throws -> [(category: String, content: String)] {
        let prompt = """
        I drafted an email reply for a user, but they edited it before sending. Analyze what they changed and identify 1-2 observations about their email writing preferences I should remember for next time.

        Context: Replying to "\(emailSubject)" from \(emailSender)

        MY DRAFT:
        \(originalDraft)

        WHAT THE USER ACTUALLY SENT:
        \(userVersion)

        Focus on concrete, reusable patterns like:
        - Tone preferences (formal vs casual, warm vs direct)
        - Greeting/sign-off style
        - Length preference (shorter/longer)
        - How they address people
        - Things they add or remove consistently

        Respond with ONLY a JSON array of observations, no other text:
        [{"category": "email_style", "content": "User prefers shorter, more direct replies without pleasantries"}]

        Only include genuinely useful observations. If the edit was minor or context-specific, return an empty array [].
        """

        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let cat = dict["category"] as? String,
                  let content = dict["content"] as? String else { return nil }
            return (category: cat, content: content)
        }
    }

    // MARK: - Private

    private func askAI(prompt: String) async throws -> [[String: Any]] {
        let anthropicKey = KeychainService.get(key: KeychainService.anthropicKey)
        let geminiKey = KeychainService.get(key: KeychainService.geminiKey)

        let text: String
        if let key = anthropicKey {
            text = try await callAnthropic(prompt: prompt, apiKey: key)
        } else if let key = geminiKey {
            text = try await callGemini(prompt: prompt, apiKey: key)
        } else {
            throw AIError.noAPIKey
        }

        // Strip markdown fences
        var cleaned = text
            .replacingOccurrences(of: "^```(?:json)?\\s*\\n?", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\n?```\\s*$", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw AIError.parseError
        }
        return array
    }

    private func callAnthropic(prompt: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "model": "claude-sonnet-4-5-20250929",
            "max_tokens": 2048,
            "messages": [["role": "user", "content": prompt]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AIError.networkError(msg)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let textBlock = content.first(where: { ($0["type"] as? String) == "text" }),
              let text = textBlock["text"] as? String else {
            throw AIError.parseError
        }
        return text
    }

    private func callGemini(prompt: String, apiKey: String) async throws -> String {
        let urlStr = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=\(apiKey)"
        let url = URL(string: urlStr)!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AIError.networkError(msg)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let textPart = parts.first,
              let text = textPart["text"] as? String else {
            throw AIError.parseError
        }
        return text
    }
}
