import SwiftUI

struct TaskListView: View {
    @State private var tasks: [FDTask] = []
    @State private var isLoading = true
    @State private var showAddSheet = false
    @State private var newTaskTitle = ""
    @State private var newTaskPriority = 3
    @State private var newTaskDeadline: Date? = nil
    @State private var deadlineChoice = ""
    @State private var showDatePicker = false
    @State private var newTaskNotes = ""
    @State private var newTaskRecurrence = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack {
                    Text("Tasks")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { showAddSheet = true }) {
                        Image(systemName: "plus")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)

                if isLoading {
                    Spacer()
                    HStack { Spacer(); ProgressView().tint(.white); Spacer() }
                    Spacer()
                } else if tasks.isEmpty {
                    Spacer()
                    HStack {
                        Spacer()
                        Text("No tasks yet")
                            .foregroundColor(.gray)
                        Spacer()
                    }
                    Spacer()
                } else {
                    taskList
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            addTaskSheet
        }
        .onAppear { Task { await loadTasks() } }
    }

    // MARK: - Task List

    private var taskList: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(tasks) { task in
                    taskRow(task)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func taskRow(_ task: FDTask) -> some View {
        HStack(spacing: 14) {
            Button(action: { complete(task) }) {
                Circle()
                    .strokeBorder(Color.white.opacity(0.3), lineWidth: 2)
                    .frame(width: 26, height: 26)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.body)
                    .foregroundColor(.white)

                if let notes = task.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(task.priorityLabel)
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(priorityColor(task.priority))

                    if !task.timeEstimate.isEmpty {
                        Text(task.timeEstimate)
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }

                    if let dl = task.deadlineLabel {
                        Text(dl)
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(task.isOverdue ? .red : .gray)
                    }

                    if task.recurrence != nil {
                        Text("↻")
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Add Task Sheet

    private var addTaskSheet: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 16) {
                    TextField("What needs doing?", text: $newTaskTitle)
                        .font(.title3)
                        .foregroundColor(.white)
                        .padding(14)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)

                    TextField("Notes (optional)", text: $newTaskNotes)
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .padding(14)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)

                    // Priority
                    optionRow("Priority") {
                        ForEach([
                            (1, "Urgent", Color.red),
                            (2, "High", Color.orange),
                            (3, "Medium", Color.white.opacity(0.6)),
                            (4, "Low", Color.gray)
                        ], id: \.0) { priority, label, color in
                            optionButton(
                                label,
                                selected: newTaskPriority == priority,
                                selectedColor: color
                            ) { newTaskPriority = priority }
                        }
                    }

                    // Recurrence
                    optionRow("Repeat") {
                        ForEach(["", "daily", "weekly", "monthly"], id: \.self) { option in
                            optionButton(
                                option.isEmpty ? "None" : option.capitalized,
                                selected: newTaskRecurrence == option
                            ) { newTaskRecurrence = option }
                        }
                    }

                    // Deadline
                    optionRow("Deadline") {
                        ForEach(["", "today", "tomorrow", "pick"], id: \.self) { option in
                            optionButton(
                                deadlineLabel(option),
                                selected: deadlineChoice == option
                            ) {
                                deadlineChoice = option
                                if option == "today" {
                                    newTaskDeadline = Date()
                                    showDatePicker = false
                                } else if option == "tomorrow" {
                                    newTaskDeadline = Calendar.current.date(byAdding: .day, value: 1, to: Date())
                                    showDatePicker = false
                                } else if option == "pick" {
                                    showDatePicker = true
                                    newTaskDeadline = newTaskDeadline ?? Date()
                                } else {
                                    newTaskDeadline = nil
                                    showDatePicker = false
                                }
                            }
                        }
                    }

                    if showDatePicker {
                        DatePicker(
                            "Due",
                            selection: Binding(
                                get: { newTaskDeadline ?? Date() },
                                set: { newTaskDeadline = $0 }
                            ),
                            in: Date()...,
                            displayedComponents: [.date]
                        )
                        .datePickerStyle(.compact)
                        .colorScheme(.dark)
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { showAddSheet = false }
                        .foregroundColor(.gray)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { addTask() }
                        .foregroundColor(.white)
                        .fontWeight(.semibold)
                        .disabled(newTaskTitle.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Actions

    private func loadTasks() async {
        isLoading = true
        tasks = (try? await APIClient.shared.fetchTasks(filter: "all")) ?? []
        isLoading = false
    }

    private func complete(_ task: FDTask) {
        Task {
            _ = try? await APIClient.shared.completeTask(id: task.id)
            await loadTasks()
        }
    }

    private func delete(_ task: FDTask) {
        Task {
            try? await APIClient.shared.deleteTask(id: task.id)
            await loadTasks()
        }
    }

    private func addTask() {
        guard !newTaskTitle.isEmpty else { return }
        let title = newTaskTitle
        let priority = newTaskPriority
        let deadline = newTaskDeadline
        let notes = newTaskNotes.isEmpty ? nil : newTaskNotes
        let recurrence = newTaskRecurrence.isEmpty ? nil : newTaskRecurrence
        newTaskTitle = ""
        newTaskPriority = 3
        newTaskDeadline = nil
        deadlineChoice = ""
        showDatePicker = false
        newTaskNotes = ""
        newTaskRecurrence = ""
        showAddSheet = false
        Task {
            _ = try? await APIClient.shared.createTask(title: title, priority: priority, notes: notes, deadline: deadline, recurrence: recurrence)
            await loadTasks()
        }
    }

    private func optionRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.gray)
                .frame(width: 70, alignment: .leading)
            content()
        }
    }

    private func optionButton(_ label: String, selected: Bool, selectedColor: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .fontWeight(selected ? .bold : .regular)
                .foregroundColor(selected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(selected ? selectedColor : Color.white.opacity(0.1))
                .cornerRadius(10)
        }
    }

    private func deadlineLabel(_ option: String) -> String {
        switch option {
        case "today": return "Today"
        case "tomorrow": return "Tomorrow"
        case "pick": return "Pick"
        default: return "None"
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
