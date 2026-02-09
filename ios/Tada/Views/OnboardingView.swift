import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var page = 0
    @State private var apiKey = ""
    @State private var provider = "gemini"
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                if page == 0 {
                    welcomePage
                } else if page == 1 {
                    apiKeyPage
                }
            }
        }
    }

    // MARK: - Welcome

    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("TaDa")
                .font(.system(size: 48, weight: .bold))
                .foregroundColor(.white)

            Text("Your ADHD-friendly\ntask assistant")
                .font(.title3)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Spacer().frame(height: 20)

            VStack(alignment: .leading, spacing: 20) {
                featureRow("target", "Focus mode", "One task at a time, no overwhelm")
                featureRow("brain", "Brain dump", "Talk or type, AI sorts it out")
                featureRow("envelope", "Email scan", "Auto-create tasks from Gmail")
                featureRow("sparkles", "AI powered", "Break down big tasks, prioritize smart")
            }
            .padding(.horizontal, 40)

            Spacer()

            Button(action: { withAnimation { page = 1 } }) {
                Text("Get started")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.white)
                    .cornerRadius(16)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - API Key

    private var apiKeyPage: some View {
        VStack(spacing: 20) {
            Spacer()

            Text("Add your AI key")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)

            Text("TaDa uses Claude or Gemini to\norganize your tasks. You bring your own key.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Spacer().frame(height: 8)

            HStack(spacing: 8) {
                providerButton("Claude", tag: "anthropic")
                providerButton("Gemini", tag: "gemini")
            }
            .padding(.horizontal, 24)

            SecureField(provider == "anthropic" ? "sk-ant-..." : "AI...", text: $apiKey)
                .font(.body)
                .foregroundColor(.white)
                .padding(16)
                .background(Color.white.opacity(0.08))
                .cornerRadius(12)
                .padding(.horizontal, 24)

            Button(action: { openKeyPage() }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.right.square")
                    Text(provider == "anthropic" ? "Get a Claude API key" : "Get a free Gemini key")
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }

            Spacer()

            Button(action: { saveAndFinish() }) {
                Text("Continue")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(apiKey.isEmpty ? Color.gray : Color.white)
                    .cornerRadius(16)
            }
            .disabled(apiKey.isEmpty)
            .padding(.horizontal, 24)

            Button(action: { skipAndFinish() }) {
                Text("Skip for now")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            .padding(.bottom, 40)
        }
    }

    // MARK: - Helpers

    private func featureRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.white.opacity(0.6))
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
    }

    private func providerButton(_ label: String, tag: String) -> some View {
        Button(action: { provider = tag }) {
            Text(label)
                .font(.subheadline)
                .fontWeight(provider == tag ? .bold : .regular)
                .foregroundColor(provider == tag ? .black : .white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(provider == tag ? Color.white : Color.white.opacity(0.1))
                .cornerRadius(12)
        }
    }

    private func openKeyPage() {
        let urlString = provider == "anthropic"
            ? "https://console.anthropic.com/settings/keys"
            : "https://aistudio.google.com/apikey"
        if let url = URL(string: urlString) {
            openURL(url)
        }
    }

    private func saveAndFinish() {
        let key = provider == "anthropic" ? KeychainService.anthropicKey : KeychainService.geminiKey
        KeychainService.save(key: key, value: apiKey)
        hasCompletedOnboarding = true
    }

    private func skipAndFinish() {
        hasCompletedOnboarding = true
    }
}
