import Foundation
import SwiftData
import SwiftUI

// MARK: - SwiftData Models

@Model
final class TaskItem: Identifiable {
    @Attribute(.unique) var id: String
    var title: String
    var notes: String?
    var isDone: Bool
    var priority: Int
    var parentId: String?
    var source: String
    var estimatedMinutes: Int?
    var createdAt: Date
    var completedAt: Date?
    var deadline: Date?
    var recurrence: String?

    init(
        title: String,
        notes: String? = nil,
        priority: Int = 3,
        parentId: String? = nil,
        source: String = "manual",
        estimatedMinutes: Int? = nil,
        deadline: Date? = nil,
        recurrence: String? = nil
    ) {
        self.id = UUID().uuidString
        self.title = title
        self.notes = notes
        self.isDone = false
        self.priority = priority
        self.parentId = parentId
        self.source = source
        self.estimatedMinutes = estimatedMinutes
        self.createdAt = Date()
        self.deadline = deadline
        self.recurrence = recurrence
    }
}

@Model
final class EmailScanItem {
    @Attribute(.unique) var id: String
    var gmailId: String
    var subject: String
    var sender: String
    var snippet: String
    var aiSummary: String?
    var aiPriority: Int
    var aiSuggestedAction: String?
    var needsResponse: Bool
    var createdTaskId: String?
    var scannedAt: Date

    init(gmailId: String, subject: String, sender: String, snippet: String) {
        self.id = UUID().uuidString
        self.gmailId = gmailId
        self.subject = subject
        self.sender = sender
        self.snippet = snippet
        self.aiPriority = 3
        self.needsResponse = false
        self.scannedAt = Date()
    }
}

@Model
final class UserMemory: Identifiable {
    @Attribute(.unique) var id: String
    var category: String
    var content: String
    var createdAt: Date
    var lastUsedAt: Date
    var useCount: Int

    init(category: String, content: String) {
        self.id = UUID().uuidString
        self.category = category
        self.content = content
        self.createdAt = Date()
        self.lastUsedAt = Date()
        self.useCount = 0
    }
}

// MARK: - Task Store (replaces APIClient + backend)

@Observable
final class TaskStore {
    static let shared = TaskStore()

    var modelContext: ModelContext?

    func setup(_ context: ModelContext) {
        self.modelContext = context
    }

    // MARK: - Fetch

    func activeTasks() -> [TaskItem] {
        guard let ctx = modelContext else { return [] }
        let predicate = #Predicate<TaskItem> { !$0.isDone }
        let descriptor = FetchDescriptor<TaskItem>(predicate: predicate, sortBy: [
            SortDescriptor(\.priority),
            SortDescriptor(\.createdAt),
        ])
        let tasks = (try? ctx.fetch(descriptor)) ?? []
        // Sort with overdue and deadline logic in memory
        return tasks.sorted { a, b in
            let aOverdue = a.deadline.map { $0 < Date() } ?? false
            let bOverdue = b.deadline.map { $0 < Date() } ?? false
            if aOverdue != bOverdue { return aOverdue }
            if a.priority != b.priority { return a.priority < b.priority }
            let aDeadline = a.deadline ?? Date.distantFuture
            let bDeadline = b.deadline ?? Date.distantFuture
            if aDeadline != bDeadline { return aDeadline < bDeadline }
            let aEst = a.estimatedMinutes ?? 999
            let bEst = b.estimatedMinutes ?? 999
            if aEst != bEst { return aEst < bEst }
            return a.createdAt < b.createdAt
        }
    }

    func allTasks() -> [TaskItem] {
        guard let ctx = modelContext else { return [] }
        let predicate = #Predicate<TaskItem> { !$0.isDone }
        let descriptor = FetchDescriptor<TaskItem>(predicate: predicate, sortBy: [
            SortDescriptor(\.priority),
            SortDescriptor(\.createdAt, order: .reverse),
        ])
        return (try? ctx.fetch(descriptor)) ?? []
    }

    // MARK: - Create

    @discardableResult
    func createTask(
        title: String,
        notes: String? = nil,
        priority: Int = 3,
        deadline: Date? = nil,
        recurrence: String? = nil,
        source: String = "manual",
        parentId: String? = nil,
        estimatedMinutes: Int? = nil
    ) -> TaskItem {
        let task = TaskItem(
            title: title,
            notes: notes,
            priority: priority,
            parentId: parentId,
            source: source,
            estimatedMinutes: estimatedMinutes,
            deadline: deadline,
            recurrence: recurrence
        )
        modelContext?.insert(task)
        try? modelContext?.save()
        NotificationService.schedule(for: task)
        return task
    }

    // MARK: - Complete

    func completeTask(_ task: TaskItem) {
        task.isDone = true
        task.completedAt = Date()
        NotificationService.cancel(for: task.id)

        // Recurring: create next instance
        if let recurrence = task.recurrence {
            var nextDeadline: Date? = nil
            if let d = task.deadline {
                let cal = Calendar.current
                switch recurrence {
                case "daily": nextDeadline = cal.date(byAdding: .day, value: 1, to: d)
                case "weekly": nextDeadline = cal.date(byAdding: .day, value: 7, to: d)
                case "monthly": nextDeadline = cal.date(byAdding: .month, value: 1, to: d)
                default: break
                }
            }
            createTask(
                title: task.title,
                notes: task.notes,
                priority: task.priority,
                deadline: nextDeadline,
                recurrence: recurrence,
                source: task.source,
                estimatedMinutes: task.estimatedMinutes
            )
        }

        try? modelContext?.save()
    }

    // MARK: - Delete

    func deleteTask(_ task: TaskItem) {
        NotificationService.cancel(for: task.id)
        modelContext?.delete(task)
        try? modelContext?.save()
    }

    // MARK: - Split (creates subtasks, marks parent done)

    func splitTask(_ task: TaskItem, subtasks: [(title: String, minutes: Int)]) {
        for st in subtasks {
            createTask(
                title: st.title,
                priority: task.priority,
                source: "claude",
                parentId: task.id,
                estimatedMinutes: st.minutes
            )
        }
        task.isDone = true
        task.completedAt = Date()
        try? modelContext?.save()
    }

    // MARK: - Brain dump (creates multiple tasks)

    func createBrainDumpTasks(_ tasks: [(title: String, notes: String?, priority: Int, minutes: Int, deadline: Date?)]) -> [TaskItem] {
        return tasks.map { t in
            createTask(
                title: t.title,
                notes: t.notes,
                priority: t.priority,
                deadline: t.deadline,
                source: "claude",
                estimatedMinutes: t.minutes
            )
        }
    }

    // MARK: - Memories

    func allMemories(limit: Int = 20) -> [UserMemory] {
        guard let ctx = modelContext else { return [] }
        var descriptor = FetchDescriptor<UserMemory>(sortBy: [
            SortDescriptor(\.lastUsedAt, order: .reverse)
        ])
        descriptor.fetchLimit = limit
        return (try? ctx.fetch(descriptor)) ?? []
    }

    @discardableResult
    func createMemory(category: String, content: String) -> UserMemory {
        let memory = UserMemory(category: category, content: content)
        modelContext?.insert(memory)
        try? modelContext?.save()
        return memory
    }

    func markMemoryUsed(_ memory: UserMemory) {
        memory.lastUsedAt = Date()
        memory.useCount += 1
        try? modelContext?.save()
    }

    func pruneMemories(maxCount: Int = 50) {
        guard let ctx = modelContext else { return }
        let descriptor = FetchDescriptor<UserMemory>(sortBy: [
            SortDescriptor(\.lastUsedAt, order: .reverse)
        ])
        let all = (try? ctx.fetch(descriptor)) ?? []
        if all.count > maxCount {
            for memory in all.dropFirst(maxCount) {
                ctx.delete(memory)
            }
            try? ctx.save()
        }
    }
}
