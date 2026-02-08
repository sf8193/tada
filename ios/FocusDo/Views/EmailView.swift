import SwiftUI

struct EmailView: View {
    @State private var isConnected = false
    @State private var hasChecked = false
    @State private var isScanning = false
    @State private var scanResult: APIClient.ScanResult?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack {
                    Text("Email")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)

                if !hasChecked {
                    Spacer()
                    HStack { Spacer(); ProgressView().tint(.white); Spacer() }
                    Spacer()
                } else if !isConnected {
                    notConnectedView
                } else if let result = scanResult {
                    resultView(result)
                } else {
                    readyView
                }
            }
        }
        .onAppear { Task { await checkStatus() } }
    }

    // MARK: - Not Connected

    private var notConnectedView: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("Connect Gmail")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)
            Text("Open this URL in your browser:")
                .font(.subheadline)
                .foregroundColor(.gray)
            Text("localhost:3000/api/email/auth")
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.white)
                .padding(12)
                .background(Color.white.opacity(0.1))
                .cornerRadius(10)
            Button("I've connected") {
                Task { await checkStatus() }
            }
            .font(.subheadline)
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.1))
            .cornerRadius(10)
            .padding(.top, 8)
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Ready to Scan

    private var readyView: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Scan your inbox and Claude will\nautomatically create tasks for\nemails that need action.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Button(action: { scan() }) {
                if isScanning {
                    HStack(spacing: 10) {
                        ProgressView().tint(.black)
                        Text("Scanning...")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.white)
                    .cornerRadius(16)
                } else {
                    Text("Scan Inbox")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white)
                        .cornerRadius(16)
                }
            }
            .disabled(isScanning)
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    // MARK: - Results

    private func resultView(_ result: APIClient.ScanResult) -> some View {
        VStack(spacing: 0) {
            // Summary
            VStack(spacing: 8) {
                if result.tasksCreated > 0 {
                    Text("\(result.tasksCreated) task\(result.tasksCreated == 1 ? "" : "s") added")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                } else {
                    Text("Inbox clear")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                }
                Text("\(result.emails.count) emails scanned, \(result.skipped) skipped")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            .padding(.top, 10)
            .padding(.bottom, 20)

            // Email breakdown
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(result.emails, id: \.subject) { email in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(email.taskCreated ? Color.green : Color.gray.opacity(0.3))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(email.sender)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                Text(email.subject)
                                    .font(.subheadline)
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                if email.taskCreated && !email.action.isEmpty {
                                    Text("→ \(email.action)")
                                        .font(.caption)
                                        .foregroundColor(.green.opacity(0.8))
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(10)
                    }
                }
                .padding(.horizontal, 20)
            }

            // Scan again
            Button(action: {
                scanResult = nil
            }) {
                Text("Scan again")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Actions

    private func checkStatus() async {
        isConnected = (try? await APIClient.shared.emailStatus()) ?? false
        hasChecked = true
    }

    private func scan() {
        isScanning = true
        Task {
            scanResult = try? await APIClient.shared.scanEmail()
            isScanning = false
        }
    }
}
