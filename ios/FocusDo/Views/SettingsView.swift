import SwiftUI

struct SettingsView: View {
    @State private var anthropicKey = ""
    @State private var geminiKey = ""
    @State private var vapiKey = ""
    @State private var vapiPhoneId = ""
    @State private var saved = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        section("AI Provider (pick one)") {
                            keyField("Anthropic API Key", text: $anthropicKey, keychainKey: KeychainService.anthropicKey)
                            linkButton("Get a Claude API key", url: "https://console.anthropic.com/settings/keys")
                            keyField("Gemini API Key", text: $geminiKey, keychainKey: KeychainService.geminiKey)
                            linkButton("Get a free Gemini key", url: "https://aistudio.google.com/apikey")
                        }

                        section("Gmail") {
                            if GmailService.shared.isSignedIn {
                                HStack(spacing: 8) {
                                    Circle().fill(Color.green).frame(width: 8, height: 8)
                                    Text("Connected")
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                    Spacer()
                                    Button("Disconnect") {
                                        GmailService.shared.signOut()
                                    }
                                    .font(.caption)
                                    .foregroundColor(.red.opacity(0.8))
                                }
                                .padding(.horizontal, 20)
                            } else {
                                HStack(spacing: 8) {
                                    Circle().fill(Color.gray.opacity(0.3)).frame(width: 8, height: 8)
                                    Text("Not connected")
                                        .font(.subheadline)
                                        .foregroundColor(.gray)
                                    Spacer()
                                    Text("Connect in Email tab")
                                        .font(.caption)
                                        .foregroundColor(.gray.opacity(0.6))
                                }
                                .padding(.horizontal, 20)
                            }
                        }

                        section("Phone Calls") {
                            keyField("Vapi API Key", text: $vapiKey, keychainKey: KeychainService.vapiKey)
                            keyField("Phone Number ID", text: $vapiPhoneId, keychainKey: KeychainService.vapiPhoneId, secure: false)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            statusRow("AI", active: !anthropicKey.isEmpty || !geminiKey.isEmpty)
                            statusRow("Gmail", active: GmailService.shared.isSignedIn)
                            statusRow("Phone Calls", active: !vapiKey.isEmpty && !vapiPhoneId.isEmpty)
                        }
                        .padding(.horizontal, 20)

                        if saved {
                            Text("Saved")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                    }
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
        }
        .onAppear { loadKeys() }
    }

    // MARK: - Components

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.gray)
                .padding(.horizontal, 20)
            content()
        }
    }

    private func keyField(_ placeholder: String, text: Binding<String>, keychainKey: String, secure: Bool = true) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.white)
            } else {
                TextField(placeholder, text: text)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.08))
        .cornerRadius(12)
        .padding(.horizontal, 20)
        .onChange(of: text.wrappedValue) { _, newValue in
            if newValue.isEmpty {
                KeychainService.delete(key: keychainKey)
            } else {
                KeychainService.save(key: keychainKey, value: newValue)
            }
            withAnimation { saved = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { saved = false }
            }
        }
    }

    private func linkButton(_ label: String, url: String) -> some View {
        Button(action: {
            if let u = URL(string: url) { openURL(u) }
        }) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.right.square")
                Text(label)
            }
            .font(.caption)
            .foregroundColor(.blue)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func statusRow(_ label: String, active: Bool) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(active ? Color.green : Color.gray.opacity(0.3))
                .frame(width: 8, height: 8)
            Text(label)
                .font(.subheadline)
                .foregroundColor(active ? .white : .gray)
        }
    }

    private func loadKeys() {
        anthropicKey = KeychainService.get(key: KeychainService.anthropicKey) ?? ""
        geminiKey = KeychainService.get(key: KeychainService.geminiKey) ?? ""
        vapiKey = KeychainService.get(key: KeychainService.vapiKey) ?? ""
        vapiPhoneId = KeychainService.get(key: KeychainService.vapiPhoneId) ?? ""
    }
}
