import SwiftUI

struct FocusView: View {
    @State private var tasks: [TaskItem] = []
    @State private var currentIndex = 0
    @State private var isSplitting = false
    @State private var dragOffset: CGFloat = 0
    @State private var errorMessage: String?
    @State private var showSettings = false
    @State private var needsAPIKey = false

    private var currentTask: TaskItem? {
        guard !tasks.isEmpty, currentIndex < tasks.count else { return nil }
        return tasks[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let task = currentTask {
                taskCard(task)
            } else {
                emptyState
            }
        }
        .onAppear { loadTasks() }
        .alert("Error", isPresented: .init(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            if needsAPIKey {
                Button("Open Settings") { showSettings = true; errorMessage = nil }
                Button("Cancel", role: .cancel) { errorMessage = nil }
            } else {
                Button("OK") { errorMessage = nil }
            }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    // MARK: - Task Card

    private func taskCard(_ task: TaskItem) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(task.priorityLabel)
                    .font(.caption)
                    .fontWeight(.bold)
                    .tracking(2)
                    .foregroundColor(task.priorityColor)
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

            Text(task.title)
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .offset(x: dragOffset)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onChanged { value in dragOffset = value.translation.width }
                        .onEnded { value in
                            if abs(value.translation.width) > 100 {
                                withAnimation(.spring()) { skipTask() }
                            }
                            withAnimation(.spring()) { dragOffset = 0 }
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

            Button(action: { splitCurrentTask() }) {
                if isSplitting {
                    ProgressView().tint(.gray)
                } else {
                    Text("Break it down")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            .disabled(isSplitting)
            .padding(.bottom, 8)

            Text("swipe to skip")
                .font(.caption2)
                .foregroundColor(.gray.opacity(0.5))
                .padding(.bottom, 24)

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

    private func loadTasks() {
        tasks = TaskStore.shared.activeTasks()
        if currentIndex >= tasks.count { currentIndex = 0 }
    }

    private func completeCurrentTask() {
        guard let task = currentTask else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        TaskStore.shared.completeTask(task)
        loadTasks()
    }

    private func splitCurrentTask() {
        guard let task = currentTask else { return }
        isSplitting = true
        Task {
            do {
                let subtasks = try await AIService.shared.splitTask(title: task.title, notes: task.notes)
                TaskStore.shared.splitTask(task, subtasks: subtasks)
                loadTasks()
            } catch {
                if case AIError.noAPIKey = error {
                    needsAPIKey = true
                } else {
                    needsAPIKey = false
                }
                errorMessage = error.localizedDescription
            }
            isSplitting = false
        }
    }

    private func skipTask() {
        if !tasks.isEmpty {
            currentIndex = (currentIndex + 1) % tasks.count
        }
    }
}
