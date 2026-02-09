import Foundation
import SwiftData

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
