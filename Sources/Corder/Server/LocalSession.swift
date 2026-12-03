import Foundation
import Security

/// Per-launch secret for the loopback API.
///
/// The server listens on 127.0.0.1 only, but every process of every local
/// user can reach that. Without a secret any of them could start a recording
/// with Corder's microphone and screen permissions, read every transcript,
/// point future transcripts at another endpoint or delete the library. The
/// Library web view gets the secret as an HttpOnly, SameSite=Strict cookie
/// set natively through WKHTTPCookieStore; it is never served over HTTP, so
/// a process that can only talk to the port has no way to learn it. `/mcp`
/// keeps its own bearer token from `mcp.json`.
enum LocalSession {
    static let cookieName = "corder_session"

    static let token: String = {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }()

    /// Paths that work without the session: the web bundle itself (static,
    /// no user data), the OAuth callback the system browser opens, and
    /// `/mcp`, which checks its own token. Everything else, every `/api`
    /// route included, needs the cookie. An allowlist, so a path spelling
    /// the router happens to accept can never skip the check.
    static func isOpenPath(_ rawPath: String) -> Bool {
        let path = String(rawPath.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
        if ["/", "/index.html", "/avatar.jpg", "/icon.svg", "/favicon.ico", "/auth/callback", "/mcp"].contains(path) {
            return true
        }
        guard path.hasPrefix("/assets/") else { return false }
        let rest = path.dropFirst("/assets/".count)
        return !rest.isEmpty && !rest.contains("/") && !rest.contains("..")
    }

    /// True when the `Cookie` header carries the session of this launch.
    static func accepts(cookieHeader: String?) -> Bool {
        guard let cookieHeader, !cookieHeader.isEmpty else { return false }
        for pair in cookieHeader.split(separator: ";") {
            let item = pair.trimmingCharacters(in: .whitespaces)
            guard item.hasPrefix(cookieName + "=") else { continue }
            if constantTimeEquals(String(item.dropFirst(cookieName.count + 1)), token) { return true }
        }
        return false
    }

    /// The cookie the Library web view carries. Host only (no Domain
    /// attribute beyond the loopback host), no expiry: it lives for this
    /// launch and the next launch overwrites it with a fresh token.
    static func cookie(host: String) -> HTTPCookie? {
        HTTPCookie(properties: [
            .name: cookieName,
            .value: token,
            .domain: host,
            .path: "/",
            .sameSitePolicy: HTTPCookieStringPolicy.sameSiteStrict,
            HTTPCookiePropertyKey("HttpOnly"): "TRUE",
        ])
    }

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<x.count { diff |= x[i] ^ y[i] }
        return diff == 0
    }
}
