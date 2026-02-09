import SwiftUI

struct EmailDraftsView: View {
    @Binding var draftedReplies: [DraftedReply]
    let isDraftingReplies: Bool
    let onSendDraft: (Int) -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if isDraftingReplies {
                Spacer()
                VStack(spacing: 16) {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.5)
                    Text("Drafting replies...")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else if draftedReplies.isEmpty {
                Spacer()
                Text("No reply needed")
                    .font(.title3)
                    .foregroundColor(.white)
                Text("AI doesn't think this one needs a response")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                Spacer()
                nextButton
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(draftedReplies.enumerated()), id: \.element.id) { index, draft in
                            draftCard(draft, at: index)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }

                nextButton
            }
        }
    }

    private var nextButton: some View {
        Button(action: { onNext() }) {
            Text("Next")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Color.white)
                .cornerRadius(14)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private func draftCard(_ draft: DraftedReply, at index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.email.senderName)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                Spacer()
                Text(draft.reason)
                    .font(.caption2)
                    .foregroundColor(.gray)
            }

            Text(draft.email.subject)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white.opacity(0.8))

            TextEditor(text: $draftedReplies[index].replyText)
                .font(.subheadline)
                .foregroundColor(.white)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 100)
                .background(Color.white.opacity(0.06))
                .cornerRadius(10)
                .disabled(draft.status == .sent)

            HStack(spacing: 8) {
                Button(action: { onSendDraft(index) }) {
                    HStack(spacing: 4) {
                        if draft.status == .sending {
                            ProgressView().tint(.black).scaleEffect(0.7)
                        }
                        Text(draft.status == .sent ? "Sent" : "Send")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(draft.status == .sent ? Color.green : Color.white)
                    .cornerRadius(10)
                }
                .disabled(draft.status == .sending || draft.status == .sent)

                Button(action: {
                    UIPasteboard.general.string = draft.replyText
                }) {
                    Text("Copy")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                }
            }

            if draft.wasEdited && draft.status != .sent {
                Text("Edited — we'll learn from your changes")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.4))
            }

            if draft.status == .failed {
                Text("Failed to send")
                    .font(.caption2)
                    .foregroundColor(.red)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05))
        .cornerRadius(14)
    }
}
