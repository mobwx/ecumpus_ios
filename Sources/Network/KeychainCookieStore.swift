import Foundation
import Security

struct StoredCookie: Codable, Sendable {
    let name: String
    let value: String
    let domain: String
    let expiresAt: TimeInterval? // nil = session cookie
}

final class KeychainCookieStore: @unchecked Sendable {
    private let service = "com.mobwx.ecumpus.session"
    private let cookiesAccount = "cookies_v1"
    private let loginAccount = "last_login_v1"
    private let lock = NSLock()

    func saveCookies(from response: HTTPURLResponse, url: URL) {
        guard let headers = response.allHeaderFields as? [String: String] else { return }
        let parsed = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        guard !parsed.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }

        var existing = loadAllUnlocked()
        let now = Date().timeIntervalSince1970

        for cookie in parsed {
            let domain = cookie.domain.lowercased()
            let key = "\(domain)|\(cookie.name)"
            if let exp = cookie.expiresDate, exp.timeIntervalSince1970 <= now {
                existing.removeValue(forKey: key)
            } else {
                existing[key] = StoredCookie(
                    name: cookie.name,
                    value: cookie.value,
                    domain: domain,
                    expiresAt: cookie.expiresDate?.timeIntervalSince1970
                )
            }
        }
        persistUnlocked(existing)
    }

    func cookieHeader(for url: URL) -> String? {
        guard let host = url.host?.lowercased() else { return nil }
        lock.lock()
        defer { lock.unlock() }

        let now = Date().timeIntervalSince1970
        let valid = loadAllUnlocked().values.filter { c in
            let domainMatches = host == c.domain || host.hasSuffix(".\(c.domain)") || c.domain.hasSuffix(host)
            if !domainMatches || c.value.isEmpty { return false }
            if let exp = c.expiresAt, exp <= now { return false }
            return true
        }
        guard !valid.isEmpty else { return nil }
        return valid.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
    }

    func authCookieExpiryDate() -> Date? {
        lock.lock()
        defer { lock.unlock() }

        let now = Date().timeIntervalSince1970
        for cookie in loadAllUnlocked().values {
            if cookie.name == "ecampus" && !cookie.value.isEmpty {
                if let exp = cookie.expiresAt {
                    return exp > now ? Date(timeIntervalSince1970: exp) : nil
                }
                return Date(timeIntervalSinceNow: 14 * 86400)
            }
        }
        return nil
    }

    func hasValidAuthCookie() -> Bool {
        authCookieExpiryDate() != nil
    }

    func clearCookiesOnly() {
        lock.lock()
        defer { lock.unlock() }
        deleteKeychainItem(account: cookiesAccount)
    }

    func saveLastLogin(_ login: String) {
        let trimmed = login.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = trimmed.data(using: .utf8) {
            writeKeychainItem(account: loginAccount, data: data)
        }
    }

    func getLastLogin() -> String {
        guard let data = readKeychainItem(account: loginAccount),
              let str = String(data: data, encoding: .utf8) else {
            return ""
        }
        return str
    }

    private func loadAllUnlocked() -> [String: StoredCookie] {
        guard let data = readKeychainItem(account: cookiesAccount) else { return [:] }
        return (try? JSONDecoder().decode([String: StoredCookie].self, from: data)) ?? [:]
    }

    private func persistUnlocked(_ map: [String: StoredCookie]) {
        if let data = try? JSONEncoder().encode(map) {
            writeKeychainItem(account: cookiesAccount, data: data)
        }
    }

    private func readKeychainItem(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        return status == errSecSuccess ? (result as? Data) : nil
    }

    private func writeKeychainItem(account: String, data: Data) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    private func deleteKeychainItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
