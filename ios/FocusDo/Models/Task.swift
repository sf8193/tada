import Foundation
import SwiftUI

// MARK: - View helpers on TaskItem

extension TaskItem {
    var priorityLabel: String {
        switch priority {
        case 1: return "URGENT"
        case 2: return "HIGH"
        case 3: return "MEDIUM"
        default: return "LOW"
        }
    }

    var priorityColor: Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white.opacity(0.6)
        default: return .gray
        }
    }

    var timeEstimate: String {
        guard let mins = estimatedMinutes else { return "" }
        if mins < 60 { return "\(mins)m" }
        return "\(mins / 60)h \(mins % 60)m"
    }

    var deadlineLabel: String? {
        guard let deadline else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(deadline) { return "Today" }
        if cal.isDateInTomorrow(deadline) { return "Tomorrow" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: deadline)
    }

    var isOverdue: Bool {
        guard let deadline else { return false }
        return deadline < Date()
    }
}
