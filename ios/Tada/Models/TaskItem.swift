import Foundation
import SwiftData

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
