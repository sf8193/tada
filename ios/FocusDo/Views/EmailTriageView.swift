import SwiftUI

struct EmailTriageView: View {
    let email: TriageEmail
    let currentIndex: Int
    let totalCount: Int
    let onAddTask: () -> Void
    let onSkip: () -> Void
    let onTrash: () -> Void
    let onReply: () -> Void

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            // Sender + date
            HStack {
                Text(email.senderName)
                    .font(.caption)
                    .foregroundColor(.gray)
                Spacer()
                Text(relativeDate(email.date))
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            // Swipeable content
            VStack(spacing: 0) {
                // Subject
                Text(email.subject)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                // Snippet
                Text(email.snippet)
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                    .padding(.top, 12)

                Spacer().frame(height: 24)

                // AI suggestion chip
                if let suggestion = email.aiSuggestion {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(priorityColor(email.aiPriority))
                            .frame(width: 8, height: 8)
                        Text(suggestion)
                            .font(.subheadline)
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(12)
                    .padding(.horizontal, 32)
                }
            }
            .offset(x: dragOffset)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in dragOffset = value.translation.width }
                    .onEnded { value in
                        if value.translation.width > 100 {
                            withAnimation(.spring()) { onAddTask() }
                        } else if value.translation.width < -100 {
                            withAnimation(.spring()) { onSkip() }
                        }
                        withAnimation(.spring()) { dragOffset = 0 }
                    }
            )

            Spacer()

            // Action buttons
            HStack(spacing: 10) {
                Button { onTrash() } label: {
                    Image(systemName: "trash")
                        .font(.title3)
                        .foregroundColor(.red.opacity(0.8))
                        .frame(width: 50, height: 56)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(16)
                }

                Button { onSkip() } label: {
                    Text("Skip")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(16)
                }

                Button { onReply() } label: {
                    Text("Reply")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(16)
                }

                Button { onAddTask() } label: {
                    Text("Add Task")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white)
                        .cornerRadius(16)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            // Swipe hint + counter
            Text("swipe to skip or add")
                .font(.caption2)
                .foregroundColor(.gray.opacity(0.5))
                .padding(.bottom, 8)

            Text("\(currentIndex + 1) of \(totalCount)")
                .font(.caption2)
                .foregroundColor(.gray.opacity(0.3))
                .padding(.bottom, 16)
        }
    }

    // MARK: - Helpers

    private func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white.opacity(0.6)
        default: return .gray
        }
    }

    private func relativeDate(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        if interval < 172800 { return "Yesterday" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }
}
