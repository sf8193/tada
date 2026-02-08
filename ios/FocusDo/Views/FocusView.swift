import SwiftUI

struct FocusView: View {
    @State private var tasks: [FDTask] = []
    @State private var currentIndex = 0
    @State private var showCompleted = false
    @State private var isLoading = true
    @State private var dragOffset: CGFloat = 0
    @State private var isSplitting = false

    private var currentTask: FDTask? {
        guard !tasks.isEmpty, currentIndex < tasks.count else { return nil }
        return tasks[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if isLoading {
                ProgressView()
                    .tint(.white)
            } else if let task = currentTask {
                taskCard(task)
            } else {
                emptyState
            }
        }
        .onAppear { Task { await loadTasks() } }
    }

    // MARK: - Task Card

    private func taskCard(_ task: FDTask) -> some View {
        VStack(spacing: 0) {
            // Priority badge
            HStack {
                Text(task.priorityLabel)
                    .font(.caption)
                    .fontWeight(.bold)
                    .tracking(2)
                    .foregroundColor(priorityColor(task.priority))
                Spacer()
                if let dl = task.deadlineLabel {
                    Text(dl)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(task.isOverdue ? .red : .gray)
                }
                if let est = task.estimatedMinutes {
                    Text("~\(est)m")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 60)

            Spacer()

            // Task title - big and centered
            Text(task.title)
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .offset(x: dragOffset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            dragOffset = value.translation.width
                        }
                        .onEnded { value in
                            if abs(value.translation.width) > 100 {
                                withAnimation(.spring()) {
                                    skipTask()
                                }
                            }
                            withAnimation(.spring()) {
                                dragOffset = 0
                            }
                        }
                )

            if let notes = task.notes, !notes.isEmpty {
                Text(notes)
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                    .padding(.top, 12)
            }

            Spacer()

            // Done button - big and satisfying
            Button(action: { completeCurrentTask() }) {
                Text("Done")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 80)
                    .background(Color.white)
                    .cornerRadius(20)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)

            // Split button
            Button(action: { splitCurrentTask() }) {
                if isSplitting {
                    ProgressView()
                        .tint(.gray)
                } else {
                    Text("Break it down")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            .disabled(isSplitting)
            .padding(.bottom, 8)

            // Skip hint
            Text("swipe to skip")
                .font(.caption2)
                .foregroundColor(.gray.opacity(0.5))
                .padding(.bottom, 24)

            // Progress
            Text("\(currentIndex + 1) of \(tasks.count)")
                .font(.caption2)
                .foregroundColor(.gray.opacity(0.3))
                .padding(.bottom, 16)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Text("Nothing to do")
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(.white)
            Text("Brain dump some thoughts\nor add a task")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Actions

    private func loadTasks() async {
        isLoading = true
        do {
            tasks = try await APIClient.shared.fetchTasks()
            currentIndex = 0
        } catch {
            print("Failed to load tasks: \(error)")
        }
        isLoading = false
    }

    private func completeCurrentTask() {
        guard let task = currentTask else { return }
        withAnimation(.spring(response: 0.3)) {
            showCompleted = true
        }

        Task {
            _ = try? await APIClient.shared.completeTask(id: task.id)
            tasks.remove(at: currentIndex)
            if currentIndex >= tasks.count { currentIndex = 0 }
            showCompleted = false
        }
    }

    private func splitCurrentTask() {
        guard let task = currentTask else { return }
        isSplitting = true
        Task {
            do {
                _ = try await APIClient.shared.splitTask(id: task.id)
                await loadTasks()
            } catch {
                print("Failed to split task: \(error)")
            }
            isSplitting = false
        }
    }

    private func skipTask() {
        if !tasks.isEmpty {
            currentIndex = (currentIndex + 1) % tasks.count
        }
    }

    private func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white.opacity(0.6)
        default: return .gray
        }
    }
}
