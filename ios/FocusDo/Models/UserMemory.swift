import Foundation
import SwiftData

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
