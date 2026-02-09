import SwiftUI

struct EmailSummaryView: View {
    let createdTasks: [TaskItem]
    let totalScanned: Int
    let skippedCount: Int
    let onScanNew: () -> Void
    let onRescanAll: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                if !createdTasks.isEmpty {
                    Text("\(createdTasks.count) task\(createdTasks.count == 1 ? "" : "s") created")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                } else if totalScanned == 0 {
                    Text("All caught up")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                } else {
                    Text("Inbox clear")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                }

                if totalScanned == 0 {
                    Text("No new emails since last scan")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                } else {
                    Text("\(totalScanned) emails scanned\(skippedCount > 0 ? " · \(skippedCount) auto-skipped" : "")")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 20)

            if !createdTasks.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(createdTasks, id: \.id) { task in
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(task.priorityColor)
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title)
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                    if let notes = task.notes, !notes.isEmpty {
                                        Text(notes)
                                            .font(.caption)
                                            .foregroundColor(.gray)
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
            } else {
                Spacer()
            }

            Button(action: { onScanNew() }) {
                Text("Scan new")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
            }
            .padding(.horizontal, 20)

            Button(action: { onRescanAll() }) {
                Text("Rescan all emails")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.bottom, 24)
        }
    }
}
