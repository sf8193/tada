import SwiftUI

struct CallView: View {
    @State private var phoneNumber = ""
    @State private var taskDescription = ""
    @State private var context = ""
    @State private var isCallingInProgress = false
    @State private var callId: String?
    @State private var callStatus = ""
    @State private var transcript: String?
    @State private var errorMessage: String?

    private var hasVapiKeys: Bool {
        KeychainService.get(key: KeychainService.vapiKey) != nil &&
        KeychainService.get(key: KeychainService.vapiPhoneId) != nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if !hasVapiKeys {
                    needsSetupView
                } else if callId != nil {
                    callStatusView
                } else {
                    callSetupView
                }
            }
            .navigationTitle("Call")
            .navigationBarTitleDisplayMode(.large)
            .alert("Error", isPresented: .init(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - Needs Setup

    private var needsSetupView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "phone")
                .font(.system(size: 40))
                .foregroundColor(.gray.opacity(0.5))
            Text("Add your Vapi API key\nin Settings to make calls")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    // MARK: - Setup View

    private var callSetupView: some View {
        VStack(spacing: 20) {
            Text("Describe the call and\nAI will handle it for you")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.top, 8)

            TextField("Phone number", text: $phoneNumber)
                .font(.title3)
                .foregroundColor(.white)
                .keyboardType(.phonePad)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            TextField("What should the AI do?", text: $taskDescription, axis: .vertical)
                .font(.body)
                .foregroundColor(.white)
                .lineLimit(3...6)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            TextField("Extra context (optional)", text: $context, axis: .vertical)
                .font(.body)
                .foregroundColor(.white)
                .lineLimit(2...4)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            Spacer()

            AsyncButton("Make Call", isLoading: isCallingInProgress, disabled: !canCall) { makeCall() }
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Status View

    private var callStatusView: some View {
        VStack(spacing: 24) {
            Spacer()

            Circle()
                .fill(statusColor)
                .frame(width: 80, height: 80)
                .overlay(
                    Image(systemName: statusIcon)
                        .font(.system(size: 32))
                        .foregroundColor(.black)
                )

            Text(callStatus.capitalized)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            Text(taskDescription)
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            if let transcript = transcript {
                ScrollView {
                    Text(transcript)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(16)
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(12)
                }
                .frame(maxHeight: 200)
                .padding(.horizontal, 16)
            }

            Spacer()

            Button(action: { reset() }) {
                Text("New Call")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Helpers

    private func modelConfig() -> [String: Any] {
        let prompt = "You are making a phone call. Task: \(taskDescription)\(context.isEmpty ? "" : "\nContext: \(context)")"
        let hasAnthropic = KeychainService.get(key: KeychainService.anthropicKey) != nil
        if hasAnthropic {
            return [
                "provider": "anthropic",
                "model": "claude-sonnet-4-5-20250929",
                "messages": [["role": "system", "content": prompt]]
            ]
        } else {
            return [
                "provider": "google",
                "model": "gemini-2.0-flash",
                "messages": [["role": "system", "content": prompt]]
            ]
        }
    }

    private var canCall: Bool {
        !phoneNumber.isEmpty && !taskDescription.isEmpty
    }

    private var statusColor: Color {
        switch callStatus {
        case "ended": return .green
        case "failed": return .red
        default: return .white
        }
    }

    private var statusIcon: String {
        switch callStatus {
        case "ended": return "checkmark"
        case "failed": return "xmark"
        default: return "phone.fill"
        }
    }

    // MARK: - Vapi API Calls

    private func makeCall() {
        guard let apiKey = KeychainService.get(key: KeychainService.vapiKey),
              let phoneId = KeychainService.get(key: KeychainService.vapiPhoneId) else {
            errorMessage = "Vapi not configured. Add keys in Settings."
            return
        }

        isCallingInProgress = true
        Task {
            do {
                let url = URL(string: "https://api.vapi.ai/call/phone")!
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                req.setValue("application/json", forHTTPHeaderField: "content-type")

                var body: [String: Any] = [
                    "phoneNumberId": phoneId,
                    "customer": ["number": phoneNumber],
                    "assistant": [
                        "firstMessage": "Hello, I'm calling on behalf of my user.",
                        "model": modelConfig()
                    ]
                ]

                req.httpBody = try JSONSerialization.data(withJSONObject: body)
                let (data, response) = try await URLSession.shared.data(for: req)

                guard let http = response as? HTTPURLResponse, http.statusCode == 201 || http.statusCode == 200 else {
                    let msg = String(data: data, encoding: .utf8) ?? "Call failed"
                    throw NSError(domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: msg])
                }

                guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let id = json["id"] as? String else {
                    throw NSError(domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
                }

                callId = id
                callStatus = (json["status"] as? String) ?? "queued"
                pollStatus(apiKey: apiKey)
            } catch {
                errorMessage = error.localizedDescription
            }
            isCallingInProgress = false
        }
    }

    private func pollStatus(apiKey: String) {
        guard let id = callId else { return }
        Task {
            while callStatus != "ended" && callStatus != "failed" {
                try? await Task.sleep(for: .seconds(3))
                let url = URL(string: "https://api.vapi.ai/call/\(id)")!
                var req = URLRequest(url: url)
                req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

                if let (data, _) = try? await URLSession.shared.data(for: req),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let status = json["status"] as? String {
                        callStatus = status
                    }
                    if let t = json["transcript"] as? String {
                        transcript = t
                    }
                }
            }
        }
    }

    private func reset() {
        phoneNumber = ""
        taskDescription = ""
        context = ""
        callId = nil
        callStatus = ""
        transcript = nil
    }
}
