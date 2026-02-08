import SwiftUI

struct SettingsView: View {
    @State private var anthropicKey = ""
    @State private var geminiKey = ""
    @State private var vapiKey = ""
    @State private var vapiPhoneId = ""
    @State private var saved = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        section("AI Provider (pick one)") {
                            keyField("Anthropic API Key", text: $anthropicKey, keychainKey: KeychainService.anthropicKey)
                            keyField("Gemini API Key", text: $geminiKey, keychainKey: KeychainService.geminiKey)
                        }

                        section("Phone Calls") {
                            keyField("Vapi API Key", text: $vapiKey, keychainKey: KeychainService.vapiKey)
                            keyField("Phone Number ID", text: $vapiPhoneId, keychainKey: KeychainService.vapiPhoneId)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            statusRow("AI", active: !anthropicKey.isEmpty || !geminiKey.isEmpty)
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

    private func keyField(_ placeholder: String, text: Binding<String>, keychainKey: String) -> some View {
        SecureField(placeholder, text: text)
            .font(.system(.body, design: .monospaced))
            .foregroundColor(.white)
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
