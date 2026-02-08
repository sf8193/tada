import Foundation
import SwiftUI

struct FDTask: Codable, Identifiable {
    let id: String
    var title: String
    var notes: String?
    var isDone: Bool
    var priority: Int
    var parentId: String?
    var source: String
    var estimatedMinutes: Int?
    var createdAt: String
    var completedAt: String?
    var deadline: String?
    var energyLevel: Int?
    var waitingOn: String?
    var recurrence: String?

    enum CodingKeys: String, CodingKey {
        case id, title, notes, priority, source, deadline, recurrence
        case isDone = "is_done"
        case parentId = "parent_id"
        case estimatedMinutes = "estimated_minutes"
        case createdAt = "created_at"
        case completedAt = "completed_at"
        case energyLevel = "energy_level"
        case waitingOn = "waiting_on"
    }

    var energyLabel: String? {
        guard let energyLevel else { return nil }
        switch energyLevel {
        case 1: return "Low energy"
        case 2: return "Med energy"
        case 3: return "High energy"
        default: return nil
        }
    }

    var priorityLabel: String {
        switch priority {
        case 1: return "URGENT"
        case 2: return "HIGH"
        case 3: return "MEDIUM"
        default: return "LOW"
        }
    }

    var timeEstimate: String {
        guard let mins = estimatedMinutes else { return "" }
        if mins < 60 { return "\(mins)m" }
        return "\(mins / 60)h \(mins % 60)m"
    }

    var deadlineLabel: String? {
        guard let deadline else { return nil }
        let fmt = ISO8601DateFormatter()
        guard let date = fmt.date(from: deadline) else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }

    var isOverdue: Bool {
        guard let deadline else { return false }
        let fmt = ISO8601DateFormatter()
        guard let date = fmt.date(from: deadline) else { return false }
        return date < Date()
    }
}

struct EmailItem: Codable, Identifiable {
    let id: String
    let subject: String
    let sender: String
    let snippet: String
    let aiSummary: String?
    let aiPriority: Int?
    let aiSuggestedAction: String?
    let needsResponse: Bool?

    enum CodingKeys: String, CodingKey {
        case id, subject, sender, snippet
        case aiSummary = "ai_summary"
        case aiPriority = "ai_priority"
        case aiSuggestedAction = "ai_suggested_action"
        case needsResponse = "needs_response"
    }
}

extension FDTask {
    var priorityColor: Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white.opacity(0.6)
        default: return .gray
        }
    }
}

struct BrainDumpResponse: Codable {
    let tasks: [FDTask]
}

struct SplitResponse: Codable {
    let subtasks: [FDTask]
}
