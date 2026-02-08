import SwiftUI

struct CallView: View {
    @State private var phoneNumber = ""
    @State private var taskDescription = ""
    @State private var context = ""
    @State private var isCallingInProgress = false
    @State private var callId: String?
    @State private var callStatus = ""
    @State private var transcript: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if callId != nil {
                    callStatusView
                } else {
                    callSetupView
                }
            }
            .navigationTitle("Call")
            .navigationBarTitleDisplayMode(.large)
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

            // Phone number
            TextField("Phone number", text: $phoneNumber)
                .font(.title3)
                .foregroundColor(.white)
                .keyboardType(.phonePad)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            // What should AI do
            TextField("What should the AI do?", text: $taskDescription, axis: .vertical)
                .font(.body)
                .foregroundColor(.white)
                .lineLimit(3...6)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            // Extra context (optional)
            TextField("Extra context (optional)", text: $context, axis: .vertical)
                .font(.body)
                .foregroundColor(.white)
                .lineLimit(2...4)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(12)

            Spacer()

            // Call button
            Button(action: { makeCall() }) {
                if isCallingInProgress {
                    ProgressView()
                        .tint(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white)
                        .cornerRadius(16)
                } else {
                    HStack {
                        Image(systemName: "phone.fill")
                        Text("Make Call")
                    }
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(canCall ? Color.white : Color.gray)
                    .cornerRadius(16)
                }
            }
            .disabled(!canCall || isCallingInProgress)
            .padding(.bottom, 24)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Status View

    private var callStatusView: some View {
        VStack(spacing: 24) {
            Spacer()

            // Animated indicator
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

    private func makeCall() {
        isCallingInProgress = true
        Task {
            do {
                let result = try await APIClient.shared.initiateCall(
                    phoneNumber: phoneNumber,
                    task: taskDescription,
                    context: context.isEmpty ? nil : context
                )
                callId = result.id
                callStatus = result.status
                pollStatus()
            } catch {
                print("Call failed: \(error)")
            }
            isCallingInProgress = false
        }
    }

    private func pollStatus() {
        guard let id = callId else { return }
        Task {
            while callStatus != "ended" && callStatus != "failed" {
                try? await Task.sleep(for: .seconds(3))
                if let status = try? await APIClient.shared.callStatus(id: id) {
                    callStatus = status.status
                    transcript = status.transcript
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
