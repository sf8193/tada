import SwiftUI

struct TaskListView: View {
    @State private var tasks: [TaskItem] = []
    @State private var showAddSheet = false
    @State private var showSettings = false
    @State private var newTaskTitle = ""
    @State private var newTaskPriority = 3
    @State private var newTaskDeadline: Date? = nil
    @State private var deadlineChoice = ""
    @State private var showDatePicker = false
    @State private var newTaskNotes = ""
    @State private var newTaskRecurrence = ""
    @State private var completingIds: Set<String> = []
    @State private var editingTask: TaskItem?
    @State private var editTitle = ""
    @State private var editNotes = ""
    @State private var editPriority = 3
    @State private var editDeadline: Date? = nil
    @State private var editDeadlineChoice = ""
    @State private var editShowDatePicker = false
    @State private var editRecurrence = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Tasks")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape")
                            .font(.title2)
                            .foregroundColor(.gray)
                    }
                    .padding(.trailing, 12)
                    Button(action: { showAddSheet = true }) {
                        Image(systemName: "plus")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)

                if tasks.isEmpty {
                    Spacer()
                    HStack { Spacer(); Text("No tasks yet").foregroundColor(.gray); Spacer() }
                    Spacer()
                } else {
                    taskList
                }
            }
        }
        .sheet(isPresented: $showAddSheet) { addTaskSheet }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $editingTask) { _ in editTaskSheet }
        .onAppear { loadTasks() }
    }

    // MARK: - Task List

    private var taskList: some View {
        List {
            ForEach(tasks, id: \.id) { task in
                taskRow(task)
                    .listRowBackground(Color.white.opacity(0.05))
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { delete(task) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
                    .swipeActions(edge: .leading) {
                        Button { complete(task) } label: {
                            Label("Done", systemImage: "checkmark")
                        }
                        .tint(.green)
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func taskRow(_ task: TaskItem) -> some View {
        let isCompleting = completingIds.contains(task.id)

        return HStack(spacing: 14) {
            Button(action: { complete(task) }) {
                ZStack {
                    Circle()
                        .strokeBorder(isCompleting ? Color.white : Color.white.opacity(0.3), lineWidth: 2)
                        .frame(width: 26, height: 26)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 26, height: 26)
                        .scaleEffect(isCompleting ? 1 : 0.001)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .scaleEffect(isCompleting ? 1 : 0.001)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.body)
                    .foregroundColor(isCompleting ? .gray : .white)
                    .strikethrough(isCompleting, color: .gray)

                if let notes = task.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                        .opacity(isCompleting ? 0.3 : 1)
                }

                HStack(spacing: 6) {
                    Text(task.priorityLabel)
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(task.priorityColor)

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
                        Text("\u{21BB}")
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                }
                .opacity(isCompleting ? 0.3 : 1)
            }
            .contentShape(Rectangle())
            .onTapGesture { startEditing(task) }

            Spacer()
        }
        .padding(.vertical, 8)
        .animation(.easeInOut(duration: 0.3), value: isCompleting)
    }

    // MARK: - Add Task Sheet

    private var addTaskSheet: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    TaskFormFields(
                        title: $newTaskTitle,
                        notes: $newTaskNotes,
                        priority: $newTaskPriority,
                        deadline: $newTaskDeadline,
                        deadlineChoice: $deadlineChoice,
                        showDatePicker: $showDatePicker,
                        recurrence: $newTaskRecurrence
                    )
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

    // MARK: - Edit Task Sheet

    private var editTaskSheet: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    TaskFormFields(
                        title: $editTitle,
                        notes: $editNotes,
                        priority: $editPriority,
                        deadline: $editDeadline,
                        deadlineChoice: $editDeadlineChoice,
                        showDatePicker: $editShowDatePicker,
                        recurrence: $editRecurrence,
                        titlePlaceholder: "Task title"
                    )
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .navigationTitle("Edit Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { editingTask = nil }
                        .foregroundColor(.gray)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { saveEdit() }
                        .foregroundColor(.white)
                        .fontWeight(.semibold)
                        .disabled(editTitle.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Actions

    private func loadTasks() {
        tasks = TaskStore.shared.allTasks()
    }

    private func complete(_ task: TaskItem) {
        guard !completingIds.contains(task.id) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation { completingIds.insert(task.id) }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            TaskStore.shared.completeTask(task)
            withAnimation {
                completingIds.remove(task.id)
                loadTasks()
            }
        }
    }

    private func delete(_ task: TaskItem) {
        TaskStore.shared.deleteTask(task)
        loadTasks()
    }

    private func startEditing(_ task: TaskItem) {
        editTitle = task.title
        editNotes = task.notes ?? ""
        editPriority = task.priority
        editDeadline = task.deadline
        editRecurrence = task.recurrence ?? ""
        editShowDatePicker = false
        if task.deadline != nil {
            let cal = Calendar.current
            if cal.isDateInToday(task.deadline!) { editDeadlineChoice = "today" }
            else if cal.isDateInTomorrow(task.deadline!) { editDeadlineChoice = "tomorrow" }
            else { editDeadlineChoice = "pick"; editShowDatePicker = true }
        } else {
            editDeadlineChoice = ""
        }
        editingTask = task
    }

    private func saveEdit() {
        guard let task = editingTask, !editTitle.isEmpty else { return }
        task.title = editTitle
        task.notes = editNotes.isEmpty ? nil : editNotes
        task.priority = editPriority
        task.deadline = editDeadline
        task.recurrence = editRecurrence.isEmpty ? nil : editRecurrence
        NotificationService.cancel(for: task.id)
        NotificationService.schedule(for: task)
        try? TaskStore.shared.modelContext?.save()
        editingTask = nil
        loadTasks()
    }

    private func addTask() {
        guard !newTaskTitle.isEmpty else { return }
        TaskStore.shared.createTask(
            title: newTaskTitle,
            notes: newTaskNotes.isEmpty ? nil : newTaskNotes,
            priority: newTaskPriority,
            deadline: newTaskDeadline,
            recurrence: newTaskRecurrence.isEmpty ? nil : newTaskRecurrence
        )
        newTaskTitle = ""
        newTaskPriority = 3
        newTaskDeadline = nil
        deadlineChoice = ""
        showDatePicker = false
        newTaskNotes = ""
        newTaskRecurrence = ""
        showAddSheet = false
        loadTasks()
    }
}
