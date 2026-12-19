import Foundation
import Security
import UIKit

struct CaptchaSession: Sendable {
    let verificationToken: String
    let captchaImage: UIImage
}

enum LoginOutcome: Sendable {
    case success
    case error(String)
}

enum EcampusError: LocalizedError {
    case sessionExpired
    case httpError(Int, String)
    case parseError(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .sessionExpired:
            return "Сессия истекла — войдите снова"
        case .httpError(let code, let context):
            return "Ошибка \(context): HTTP \(code)"
        case .parseError(let msg):
            return msg
        case .invalidResponse:
            return "Некорректный ответ сервера"
        }
    }
}

/// Отключает авто-редиректы (чтобы точно ловить 302 при входе/истечении сессии)
/// и добавляет официальные корневые сертификаты GlobalSign Root R46/E46/R6 для *.ncfu.ru.
private final class EcampusSessionDelegate: NSObject, URLSessionDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let bundledAnchors: [SecCertificate]

    override init() {
        var certs: [SecCertificate] = []
        for name in ["globalsign_r46", "globalsign_e46", "globalsign_r6"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "der"),
               let data = try? Data(contentsOf: url),
               let cert = SecCertificateCreateWithData(nil, data as CFData) {
                certs.append(cert)
            }
        }
        self.bundledAnchors = certs
        super.init()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        let host = challenge.protectionSpace.host.lowercased()
        guard host == "ncfu.ru" || host.hasSuffix(".ncfu.ru") else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        // Сначала проверяем системным хранилищем
        var error: CFError?
        if SecTrustEvaluateWithError(serverTrust, &error) {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
            return
        }

        // Если на старой iOS нет GlobalSign Root R46 — добавляем встроенные корневые сертификаты GlobalSign
        if !bundledAnchors.isEmpty {
            SecTrustSetAnchorCertificates(serverTrust, bundledAnchors as CFArray)
            SecTrustSetAnchorCertificatesOnly(serverTrust, false)
            if SecTrustEvaluateWithError(serverTrust, &error) {
                completionHandler(.useCredential, URLCredential(trust: serverTrust))
                return
            }
        }

        completionHandler(.performDefaultHandling, nil)
    }
}

final class EcampusClient: @unchecked Sendable {
    private let baseUrl = "https://ecampus.ncfu.ru"
    private let cookieStore = KeychainCookieStore()
    private let delegate = EcampusSessionDelegate()
    private let session: URLSession
    private let cacheUrl: URL
    private let userpicUrl: URL

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)

        let docs = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        self.cacheUrl = docs.appendingPathComponent("ecampus_cache_v1.json")
        self.userpicUrl = docs.appendingPathComponent("ecampus_userpic.jpg")
    }

    func isLoggedIn() -> Bool { cookieStore.hasValidAuthCookie() }
    func sessionExpiryDate() -> Date? { cookieStore.authCookieExpiryDate() }
    func savedLogin() -> String { cookieStore.getLastLogin() }

    func logout() {
        cookieStore.clearCookiesOnly()
        try? FileManager.default.removeItem(at: cacheUrl)
        try? FileManager.default.removeItem(at: userpicUrl)
    }

    func loadCache() -> CachedPortalData {
        guard let data = try? Data(contentsOf: cacheUrl),
              let decoded = try? JSONDecoder().decode(CachedPortalData.self, from: data) else {
            return CachedPortalData()
        }
        return decoded
    }

    func saveCache(_ data: CachedPortalData) {
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: cacheUrl, options: .atomic)
        }
    }

    func loadCachedUserpic() -> UIImage? {
        guard let data = try? Data(contentsOf: userpicUrl) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - Auth

    func fetchLoginForm() async throws -> CaptchaSession {
        cookieStore.clearCookiesOnly()

        let (htmlData, loginResp) = try await performRequest(path: "/Account/Login", method: "GET")
        guard (200...299).contains(loginResp.statusCode) else {
            throw EcampusError.httpError(loginResp.statusCode, "страницы входа")
        }
        let html = String(data: htmlData, encoding: .utf8) ?? ""
        guard let token = extractVerificationToken(from: html) else {
            throw EcampusError.parseError("Не найден токен формы входа")
        }

        let (imgData, captchaResp) = try await performRequest(path: "/Captcha/Captcha", method: "GET")
        guard (200...299).contains(captchaResp.statusCode) else {
            throw EcampusError.httpError(captchaResp.statusCode, "капчи")
        }
        guard let image = UIImage(data: imgData) else {
            throw EcampusError.parseError("Не удалось декодировать капчу")
        }

        return CaptchaSession(verificationToken: token, captchaImage: image)
    }

    func login(
        username: String,
        password: String,
        captchaCode: String,
        verificationToken: String
    ) async -> LoginOutcome {
        do {
            let fields: [(String, String)] = [
                ("__RequestVerificationToken", verificationToken),
                ("Login", username.trimmingCharacters(in: .whitespacesAndNewlines)),
                ("Password", password),
                ("Code", captchaCode.trimmingCharacters(in: .whitespacesAndNewlines)),
                ("RememberMe", "true")
            ]
            let bodyStr = fields.map { "\(formEncode($0.0))=\(formEncode($0.1))" }.joined(separator: "&")
            let bodyData = bodyStr.data(using: .utf8)

            let (data, resp) = try await performRequest(
                path: "/Account/Login",
                method: "POST",
                contentType: "application/x-www-form-urlencoded; charset=utf-8",
                body: bodyData
            )

            if (resp.statusCode == 302 || resp.statusCode == 301) && cookieStore.hasValidAuthCookie() {
                cookieStore.saveLastLogin(username)
                return .success
            }

            let html = String(data: data, encoding: .utf8) ?? ""
            let serverErr = extractValidationErrors(from: html)
            let msg = serverErr.isEmpty
                ? "Неверный логин, пароль или ответ капчи (HTTP \(resp.statusCode))"
                : serverErr
            return .error(msg)
        } catch {
            return .error("Ошибка сети: \(error.localizedDescription)")
        }
    }

    // MARK: - Portal Pages & APIs

    func fetchSchedulePage() async throws -> (ScheduleViewModel, String?) {
        let html = try await fetchAuthedHtml(path: "/schedule/my/student")
        let pic = extractUserpicPath(from: html)
        guard let rawJson = extractViewModelJson(from: html) else {
            throw EcampusError.parseError("Не удалось прочитать данные расписания")
        }
        let sanitized = sanitizeEmbeddedDates(rawJson)
        guard let data = sanitized.data(using: .utf8) else {
            throw EcampusError.parseError("Ошибка кодировки расписания")
        }
        let model = try JSONDecoder().decode(ScheduleViewModel.self, from: data)
        return (model, pic)
    }

    func fetchScheduleWeek(dateBegin: String, targetId: Int64, targetType: Int) async throws -> [ScheduleDayDto] {
        let payloads = [
            "{\"date\":\"\(dateBegin)\",\"Id\":\(targetId),\"targetType\":\(targetType)}",
            "{\"date\":\"\(dateBegin)\",\"id\":\(targetId),\"targetType\":\(targetType)}",
            "{\"date\":\"\(dateBegin)\",\"Id\":\(targetId),\"Type\":\(targetType)}"
        ]

        var lastError: Error = EcampusError.parseError("Не удалось загрузить неделю")
        for payload in payloads {
            do {
                let (data, resp) = try await performRequest(
                    path: "/Schedule/GetSchedule",
                    method: "POST",
                    contentType: "application/json; charset=utf-8",
                    body: payload.data(using: .utf8)
                )
                if resp.statusCode == 302 { throw EcampusError.sessionExpired }
                guard (200...299).contains(resp.statusCode) else {
                    throw EcampusError.httpError(resp.statusCode, "загрузки недели")
                }
                let text = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty || text == "null" { return [] }

                if let arr = try? JSONDecoder().decode([ScheduleDayDto].self, from: data) {
                    return arr
                }
                if let wrapped = try? JSONDecoder().decode(ScheduleDaysWrapper.self, from: data) {
                    return wrapped.resolved
                }
                return []
            } catch EcampusError.sessionExpired {
                throw EcampusError.sessionExpired
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    func fetchStudiesPage() async throws -> (StudiesViewModel, String?) {
        let html = try await fetchAuthedHtml(path: "/studies")
        let pic = extractUserpicPath(from: html)
        guard let rawJson = extractViewModelJson(from: html),
              let data = rawJson.data(using: .utf8) else {
            throw EcampusError.parseError("Не удалось прочитать список предметов")
        }
        let model = try JSONDecoder().decode(StudiesViewModel.self, from: data)
        return (model, pic)
    }

    func fetchTermCourses(studentId: Int64, termId: Int64) async throws -> [CourseDto] {
        let payload = "{\"studentId\":\(studentId),\"termId\":\(termId)}"
        let (data, resp) = try await performRequest(
            path: "/studies/GetCourses",
            method: "POST",
            contentType: "application/json; charset=utf-8",
            body: payload.data(using: .utf8)
        )
        if resp.statusCode == 302 { throw EcampusError.sessionExpired }
        guard (200...299).contains(resp.statusCode) else {
            throw EcampusError.httpError(resp.statusCode, "загрузки предметов")
        }
        let text = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text == "null" { return [] }

        if let arr = try? JSONDecoder().decode([CourseDto].self, from: data) {
            return arr
        }
        if let wrapped = try? JSONDecoder().decode(CoursesWrapper.self, from: data) {
            return wrapped.resolved
        }
        return []
    }

    func fetchLessons(studentId: Int64, lessonTypeId: Int64) async throws -> [LessonDto] {
        let payload = "{\"studentId\":\(studentId),\"lessonTypeId\":\(lessonTypeId)}"
        let (data, resp) = try await performRequest(
            path: "/studies/GetLessons",
            method: "POST",
            contentType: "application/json; charset=utf-8",
            body: payload.data(using: .utf8)
        )
        if resp.statusCode == 302 { throw EcampusError.sessionExpired }
        guard (200...299).contains(resp.statusCode) else {
            throw EcampusError.httpError(resp.statusCode, "загрузки занятий")
        }
        let text = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text == "null" { return [] }
        return try JSONDecoder().decode([LessonDto].self, from: data)
    }

    func fetchProfilePage() async throws -> (ProfileViewModel, String?) {
        let html = try await fetchAuthedHtml(path: "/details")
        let pic = extractUserpicPath(from: html)
        guard let rawJson = extractViewModelJson(from: html),
              let data = rawJson.data(using: .utf8) else {
            throw EcampusError.parseError("Не удалось прочитать профиль")
        }
        let model = try JSONDecoder().decode(ProfileViewModel.self, from: data)
        return (model, pic)
    }

    func fetchUserpic(relativePath: String) async -> UIImage? {
        let path = relativePath.hasPrefix("http") ? relativePath : "\(baseUrl)\(relativePath)"
        guard let url = URL(string: path) else { return nil }
        var req = URLRequest(url: url)
        if let cookieHeader = cookieStore.cookieHeader(for: url) {
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        }
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let image = UIImage(data: data) else {
            return nil
        }
        try? data.write(to: userpicUrl, options: .atomic)
        return image
    }

    // MARK: - Internal HTTP & Parsers

    private func fetchAuthedHtml(path: String) async throws -> String {
        let (data, resp) = try await performRequest(path: path, method: "GET")
        if resp.statusCode == 302,
           let loc = resp.value(forHTTPHeaderField: "Location"),
           loc.lowercased().contains("login") {
            throw EcampusError.sessionExpired
        }
        guard (200...299).contains(resp.statusCode) else {
            throw EcampusError.httpError(resp.statusCode, path)
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func performRequest(
        path: String,
        method: String,
        contentType: String? = nil,
        body: Data? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: "\(baseUrl)\(path)") else {
            throw EcampusError.invalidResponse
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
        if let ct = contentType {
            req.setValue(ct, forHTTPHeaderField: "Content-Type")
        }
        if let cookieHeader = cookieStore.cookieHeader(for: url) {
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        }
        req.httpBody = body

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw EcampusError.invalidResponse
        }
        cookieStore.saveCookies(from: http, url: url)
        return (data, http)
    }

    private func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private func extractVerificationToken(from html: String) -> String? {
        let patterns = [
            #"name="__RequestVerificationToken"[^>]*value="([^"]+)""#,
            #"value="([^"]+)"[^>]*name="__RequestVerificationToken""#,
            #"name='__RequestVerificationToken'[^>]*value='([^']+)'"#
        ]
        for pattern in patterns {
            if let match = firstRegexGroup(pattern: pattern, in: html), !match.isEmpty {
                return match
            }
        }
        return nil
    }

    private func extractUserpicPath(from html: String) -> String? {
        let pattern = #"class="[^"]*userpic[^"]*"[\s\S]{0,250}?<img[^>]*src="([^"]+)""#
        return firstRegexGroup(pattern: pattern, in: html)
    }

    private func extractValidationErrors(from html: String) -> String {
        var messages: [String] = []
        let patterns = [
            #"class="[^"]*validation-summary-errors[^"]*"[\s\S]{0,600}?<li[^>]*>(.*?)</li>"#,
            #"class="[^"]*field-validation-error[^"]*"[^>]*>(.*?)</span>"#
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
                continue
            }
            let ns = html as NSString
            let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
            for m in matches where m.numberOfRanges > 1 {
                let raw = ns.substring(with: m.range(at: 1))
                let stripped = raw.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !stripped.isEmpty { messages.append(stripped) }
            }
        }
        return messages.joined(separator: ". ")
    }

    private func firstRegexGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1 else {
            return nil
        }
        return ns.substring(with: match.range(at: 1))
    }

    private func extractViewModelJson(from html: String) -> String? {
        guard let markerRange = html.range(of: "var viewModel") else { return nil }
        guard let openBrace = html[markerRange.upperBound...].firstIndex(of: "{") else { return nil }

        var depth = 0
        var inString = false
        var quoteChar: Character = "\""
        var escaped = false

        var idx = openBrace
        while idx < html.endIndex {
            let ch = html[idx]
            if inString {
                if escaped {
                    escaped = false
                } else if ch == "\\" {
                    escaped = true
                } else if ch == quoteChar {
                    inString = false
                }
            } else {
                if ch == "\"" || ch == "'" {
                    inString = true
                    quoteChar = ch
                } else if ch == "{" {
                    depth += 1
                } else if ch == "}" {
                    depth -= 1
                    if depth == 0 {
                        return String(html[openBrace...idx])
                    }
                }
            }
            idx = html.index(after: idx)
        }
        return nil
    }

    private func sanitizeEmbeddedDates(_ raw: String) -> String {
        let pattern = #"JSON\.parse\("\\"([^"\\]+)\\""\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return raw }
        let ns = raw as NSString
        return regex.stringByReplacingMatches(
            in: raw,
            range: NSRange(location: 0, length: ns.length),
            withTemplate: "\"$1\""
        )
    }
}

private struct ScheduleDaysWrapper: Codable {
    let weekdays: [ScheduleDayDto]?
    let WeekDays: [ScheduleDayDto]?
    let Data: [ScheduleDayDto]?
    var resolved: [ScheduleDayDto] { weekdays ?? WeekDays ?? Data ?? [] }
}

private struct CoursesWrapper: Codable {
    let Courses: [CourseDto]?
    let courses: [CourseDto]?
    var resolved: [CourseDto] { Courses ?? courses ?? [] }
}
