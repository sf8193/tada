import Foundation

actor APIClient {
    static let shared = APIClient()

    private let baseURL = "http://localhost:3000/api"

    private func request<T: Decodable>(_ method: String, _ path: String, body: Data? = nil) async throws -> T {
        var req = URLRequest(url: URL(string: "\(baseURL)\(path)")!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        let (data, _) = try await URLSession.shared.data(for: req)
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: - Tasks

    func fetchTasks(filter: String = "active") async throws -> [FDTask] {
        try await request("GET", "/tasks?filter=\(filter)")
    }

    func createTask(title: String, priority: Int = 3, notes: String? = nil, deadline: Date? = nil, energyLevel: Int? = nil, waitingOn: String? = nil, recurrence: String? = nil) async throws -> FDTask {
        var body: [String: Any] = [
            "title": title,
            "priority": priority,
        ]
        if let notes { body["notes"] = notes }
        if let deadline {
            let fmt = ISO8601DateFormatter()
            body["deadline"] = fmt.string(from: deadline)
        }
        if let energyLevel { body["energyLevel"] = energyLevel }
        if let waitingOn { body["waitingOn"] = waitingOn }
        if let recurrence { body["recurrence"] = recurrence }
        let data = try JSONSerialization.data(withJSONObject: body)
        return try await request("POST", "/tasks", body: data)
    }

    func completeTask(id: String) async throws -> FDTask {
        let body = try JSONSerialization.data(withJSONObject: ["isDone": true])
        return try await request("PATCH", "/tasks/\(id)", body: body)
    }

    func deleteTask(id: String) async throws {
        let _: [String: Bool] = try await request("DELETE", "/tasks/\(id)")
    }

    func splitTask(id: String) async throws -> SplitResponse {
        try await request("POST", "/tasks/\(id)/split")
    }

    // MARK: - Brain Dump

    func brainDump(text: String) async throws -> BrainDumpResponse {
        let body = try JSONSerialization.data(withJSONObject: ["text": text])
        return try await request("POST", "/tasks/brain-dump", body: body)
    }

    // MARK: - Email

    struct ScanResult: Decodable {
        let tasksCreated: Int
        let skipped: Int
        let emails: [ScannedEmail]
    }

    struct ScannedEmail: Decodable, Identifiable {
        var id: String { subject }
        let subject: String
        let sender: String
        let action: String
        let taskCreated: Bool
    }

    func scanEmail() async throws -> ScanResult {
        try await request("POST", "/email/scan")
    }

    struct EmailStatus: Decodable { let connected: Bool }
    func emailStatus() async throws -> Bool {
        let status: EmailStatus = try await request("GET", "/email/status")
        return status.connected
    }

    // MARK: - Calls

    struct CallResult: Decodable { let id: String; let status: String }
    func initiateCall(phoneNumber: String, task: String, context: String? = nil) async throws -> CallResult {
        var body: [String: String] = ["phoneNumber": phoneNumber, "task": task]
        if let context { body["context"] = context }
        let data = try JSONSerialization.data(withJSONObject: body)
        return try await request("POST", "/calls/initiate", body: data)
    }

    struct CallStatus: Decodable { let id: String; let status: String; let transcript: String? }
    func callStatus(id: String) async throws -> CallStatus {
        try await request("GET", "/calls/\(id)/status")
    }
}
