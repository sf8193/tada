import Foundation

enum AIError: LocalizedError {
    case noAPIKey
    case parseError
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "No API key set. Add one in Settings."
        case .parseError: return "Failed to parse AI response."
        case .networkError(let msg): return msg
        }
    }
}

actor AIService {
    static let shared = AIService()

    // MARK: - Split Task

    func splitTask(title: String, notes: String?) async throws -> [(title: String, minutes: Int)] {
        let notesPart = notes.map { "\nNotes: \($0)" } ?? ""
        let prompt = """
        Break this task into 2-5 small, concrete subtasks. Each should take under 30 minutes.

        Task: \(title)\(notesPart)

        Respond with ONLY a JSON array, no other text:
        [{"title": "subtask description", "estimatedMinutes": 15}]
        """
        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let t = dict["title"] as? String,
                  let m = dict["estimatedMinutes"] as? Int else { return nil }
            return (title: t, minutes: m)
        }
    }

    // MARK: - Brain Dump

    func organizeBrainDump(text: String) async throws -> [(title: String, notes: String?, priority: Int, minutes: Int, deadline: String?)] {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let today = df.string(from: Date())

        let prompt = """
        You are a task organizer for someone with ADHD. Take this brain dump and turn it into clear, actionable tasks.

        Today's date: \(today)

        Brain dump:
        \(text)

        For each task:
        - Clear, specific title (action verb + object)
        - Notes with extra context from the dump (null if none)
        - Priority: 1=urgent, 2=high, 3=medium, 4=low
        - Estimated minutes (realistic, round to 5)
        - Deadline as "YYYY-MM-DD" if mentioned or implied, null otherwise

        Respond with ONLY a JSON array, no other text:
        [{"title":"...", "notes":null, "priority":3, "estimatedMinutes":15, "deadline":null}]
        """
        let array = try await askAI(prompt: prompt)
        return array.compactMap { dict in
            guard let t = dict["title"] as? String,
                  let p = dict["priority"] as? Int,
                  let m = dict["estimatedMinutes"] as? Int else { return nil }
            return (
                title: t,
                notes: dict["notes"] as? String,
                priority: p,
                minutes: m,
                deadline: dict["deadline"] as? String
            )
        }
    }

    // MARK: - Private

    private func askAI(prompt: String) async throws -> [[String: Any]] {
        let anthropicKey = KeychainService.get(key: KeychainService.anthropicKey)
        let geminiKey = KeychainService.get(key: KeychainService.geminiKey)

        let text: String
        if let key = anthropicKey {
            text = try await callAnthropic(prompt: prompt, apiKey: key)
        } else if let key = geminiKey {
            text = try await callGemini(prompt: prompt, apiKey: key)
        } else {
            throw AIError.noAPIKey
        }

        // Strip markdown fences
        var cleaned = text
            .replacingOccurrences(of: "^```(?:json)?\\s*\\n?", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\n?```\\s*$", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw AIError.parseError
        }
        return array
    }

    private func callAnthropic(prompt: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "model": "claude-sonnet-4-5-20250929",
            "max_tokens": 2048,
            "messages": [["role": "user", "content": prompt]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AIError.networkError(msg)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let textBlock = content.first(where: { ($0["type"] as? String) == "text" }),
              let text = textBlock["text"] as? String else {
            throw AIError.parseError
        }
        return text
    }

    private func callGemini(prompt: String, apiKey: String) async throws -> String {
        let urlStr = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=\(apiKey)"
        let url = URL(string: urlStr)!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AIError.networkError(msg)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let textPart = parts.first,
              let text = textPart["text"] as? String else {
            throw AIError.parseError
        }
        return text
    }
}
