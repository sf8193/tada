import Foundation
import Security

enum KeychainService {
    static func save(key: String, value: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    static func get(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }

    // Key constants
    static let anthropicKey = "com.tada.anthropic-api-key"
    static let geminiKey = "com.tada.gemini-api-key"
    static let vapiKey = "com.tada.vapi-api-key"
    static let vapiPhoneId = "com.tada.vapi-phone-id"
    static let googleClientId = "com.tada.google-client-id"
    static let googleAccessToken = "com.tada.google-access-token"
    static let googleRefreshToken = "com.tada.google-refresh-token"
    static let gmailLastScan = "com.tada.gmail-last-scan"
}
