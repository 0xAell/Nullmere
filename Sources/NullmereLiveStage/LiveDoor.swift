import Foundation
import NullmereLive
import NullmereRealm

/// The way into a realm: where it is, and who the player is there.
public enum LiveDoor {
    public struct Address: Sendable {
        public let server: URL
        public let database: String
        /// Shared by the Mac and Companion within their separate keychains.
        public let identityKey: String
    }

    /// A realm's address read from one line of text: a server and, as its
    /// path, the name of the realm's database there, as in
    /// `https://maincloud.spacetimedb.com/nullmere-online`. Nil where the
    /// text is no such address.
    public static func address(_ text: String) -> Address? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: text), var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              parts.percentEncodedUser == nil, parts.percentEncodedPassword == nil,
              let host = parts.host, !host.isEmpty else { return nil }
        // Foundation can report nil for an empty or overflowing port.
        // A bracketed IPv6 host with no port ends at its closing bracket.
        let authority = text.dropFirst(scheme.count + 3).prefix { !"/?#".contains($0) }
        if authority.contains(":") && !authority.hasSuffix("]") {
            guard let port = parts.port, (1...65535).contains(port) else { return nil }
        }
        let names = url.path.split(separator: "/")
        guard names.count == 1, let name = names.first,
              name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        parts.scheme = scheme
        if parts.port == (scheme == "https" ? 443 : 80) { parts.port = nil }
        parts.path = ""
        parts.query = nil
        parts.fragment = nil
        guard let server = parts.url else { return nil }
        // Old keys named only the host and database. Retain them on the
        // shipped realm and documented local servers. Elsewhere the old
        // token's origin is ambiguous, so never copy or fall back to it.
        let origin = server.absoluteString.lowercased()
        let scope: String
        switch origin {
        case "https://maincloud.spacetimedb.com", "http://127.0.0.1:3000", "http://localhost:3000":
            scope = host.lowercased()
        default:
            scope = origin
        }
        return Address(server: server, database: String(name), identityKey: "\(scope)/\(name)")
    }

    /// Opens a line to a realm as the identity a store keeps, or as a new
    /// one the server makes, which the store keeps from then on: the
    /// player comes back to the same city.
    public static func open(server: URL, database: String, keeping store: any IdentityStore) async throws -> LiveClient {
        if let credentials = kept(in: store) {
            return try await LiveClient.open(server: server, database: database, credentials: credentials)
        }
        let client = try await LiveClient.open(server: server, database: database)
        try store.save(String(decoding: try JSONEncoder().encode(client.credentials), as: UTF8.self))
        return client
    }

    /// The credentials a store keeps, if it keeps any that read.
    static func kept(in store: any IdentityStore) -> SpacetimeCredentials? {
        guard let text = store.load(), let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(SpacetimeCredentials.self, from: data)
    }
}
