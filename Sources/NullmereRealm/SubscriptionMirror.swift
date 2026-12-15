import Foundation

/// The rows a SpacetimeDB subscription watches, kept as the server's
/// messages tell them: every row the queries match when the subscription
/// takes, then, transaction by transaction, the rows each let go and
/// wrote. Kept by the thread that hears the messages, in the order they
/// come, and read whole by whoever asks: a client reads what the realm
/// pushed rather than ask after it.
public final class SubscriptionMirror: @unchecked Sendable {
    /// A table's columns in the order the module declares them, which is
    /// how a transaction's rows come, and the column that tells its rows
    /// apart.
    public struct Table: Sendable, Equatable {
        public let columns: [String]
        public let key: String

        public init(columns: [String], key: String) {
            self.columns = columns
            self.key = key
        }
    }

    /// The realm module's tables and views a keeper's Mac watches.
    public static let realm: [String: Table] = [
        "status": Table(columns: ["id", "version", "status"], key: "id"),
        "my_view": Table(columns: ["keeper", "version", "view", "events"], key: "keeper"),
        "my_view_parts": Table(columns: ["key", "keeper", "name", "version", "text"], key: "key"),
        "my_replies": Table(columns: ["nonce", "keeper", "payload"], key: "nonce"),
    ]

    /// The queries that watch every one of the realm's tables a keeper reads.
    public static let realmQueries = ["SELECT * FROM status", "SELECT * FROM my_view", "SELECT * FROM my_view_parts",
                                      "SELECT * FROM my_replies"]

    private let lock = NSLock()
    private let tables: [String: Table]
    private var rows: [String: [String: [JSONValue]]] = [:]
    private var live = false
    private var heard = 0
    private var connections = 0

    public init(tables: [String: Table] = SubscriptionMirror.realm) {
        self.tables = tables
    }

    /// Whether the rows are the server's as they stand: the subscription
    /// took on this connection, and the line hasn't dropped since.
    public var isLive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return live
    }

    /// How many of the server's words have been taken: one more each time
    /// the rows may have changed.
    public var updates: Int {
        lock.lock()
        defer { lock.unlock() }
        return heard
    }

    /// How many times the subscription has taken: one more for each
    /// connection, its rows read afresh.
    public var connection: Int {
        lock.lock()
        defer { lock.unlock() }
        return connections
    }

    /// The line dropped: what is written meanwhile won't be told, so the
    /// rows held are no longer the server's.
    public func lost() {
        lock.lock()
        live = false
        lock.unlock()
    }

    /// Every row of a table, in the order of its columns.
    public func rows(of table: String) -> [[JSONValue]] {
        lock.lock()
        defer { lock.unlock() }
        return Array((rows[table] ?? [:]).values)
    }

    /// The row of a table whose key is `key`.
    public func row(of table: String, key: String) -> [JSONValue]? {
        lock.lock()
        defer { lock.unlock() }
        return rows[table]?[key]
    }

    /// Every table's rows at one moment, none of them halfway through a
    /// transaction.
    public func snapshot() -> [String: [[JSONValue]]] {
        lock.lock()
        defer { lock.unlock() }
        return rows.mapValues { Array($0.values) }
    }

    /// Takes a message from the server. A broken update leaves the last
    /// complete snapshot intact, but it cannot be extended until the server
    /// sends a new initial subscription.
    @discardableResult
    public func apply(_ text: String) -> Bool {
        receive(text) == .changed
    }

    enum Receipt: Equatable {
        case changed
        case other
        case refused(String)
        case invalid
    }

    /// Parse the envelope once, for both the socket and the mirror.
    func receive(_ text: String) -> Receipt {
        let receipt = read(text)
        switch receipt {
        case .invalid, .refused: lost()
        case .changed, .other: break
        }
        return receipt
    }

    private func read(_ text: String) -> Receipt {
        guard let message = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              message.count == 1, let kind = message.keys.first else { return .invalid }
        let body = message[kind] as? [String: Any]
        let update: Any?
        let first = kind == "InitialSubscription"
        switch kind {
        case "InitialSubscription":
            update = body?["database_update"]
        case "TransactionUpdateLight":
            update = body?["update"]
        case "TransactionUpdate":
            guard let status = body?["status"] as? [String: Any] else { return .invalid }
            if status["Failed"] != nil || status["OutOfEnergy"] != nil { return .other }
            update = status["Committed"]
        case "SubscriptionError":
            return .refused(body?["error"] as? String ?? "The realm refused the subscription.")
        default:
            return .other
        }
        // Validate all watched rows before touching any table. In particular,
        // never apply the deletion half of a replacement with a bad insert.
        guard let changed = (update as? [String: Any])?["tables"] as? [[String: Any]] else { return .invalid }
        var changes: [(name: String, key: Int, deletes: [[JSONValue]], inserts: [[JSONValue]])] = []
        for entry in changed {
            guard let name = entry["table_name"] as? String else { return .invalid }
            guard let table = tables[name] else { continue }
            guard let key = table.columns.firstIndex(of: table.key),
                  let updates = entry["updates"] as? [[String: Any]] else { return .invalid }
            var deletes: [[JSONValue]] = [], inserts: [[JSONValue]] = []
            for update in updates {
                guard let removed = update["deletes"] as? [Any], let added = update["inserts"] as? [Any] else { return .invalid }
                for value in removed {
                    guard let row = Self.keyedRow(value, of: table, key: key) else { return .invalid }
                    deletes.append(row)
                }
                for value in added {
                    guard let row = Self.keyedRow(value, of: table, key: key, inserting: true) else { return .invalid }
                    inserts.append(row)
                }
            }
            changes.append((name, key, deletes, inserts))
        }
        lock.lock()
        defer { lock.unlock() }
        guard first || live else { return .other }
        if first {
            rows = [:]
            live = true
            connections += 1
        }
        for (name, key, deletes, inserts) in changes {
            var kept = rows[name] ?? [:]
            for row in deletes { kept[Self.key(row[key])] = nil }
            for row in inserts { kept[Self.key(row[key])] = row }
            rows[name] = kept
        }
        heard += 1
        return .changed
    }

    private static func keyedRow(_ value: Any, of table: Table, key: Int, inserting: Bool = false) -> [JSONValue]? {
        // A deletion needs only a key. A replacement must also carry
        // every requested column, or the typed world could lose a city.
        guard let row = row(value, of: table, requireAllColumns: inserting), row.indices.contains(key) else { return nil }
        switch row[key] {
        case .string, .number, .bool: return row
        default: return nil
        }
    }

    /// A row as a message has it, in the order of the table's columns: a
    /// transaction's rows come as JSON arrays of their values in that
    /// order, the first rows as JSON objects by column; each is the text
    /// of its JSON.
    static func row(_ value: Any, of table: Table, requireAllColumns: Bool = false) -> [JSONValue]? {
        var read = value
        if let text = value as? String {
            guard let parsed = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { return nil }
            read = parsed
        }
        if let values = read as? [Any] {
            guard !requireAllColumns || values.count >= table.columns.count else { return nil }
            return values.map(JSONValue.init(parsed:))
        }
        if let byName = read as? [String: Any] {
            guard !requireAllColumns || table.columns.allSatisfy({ byName[$0] != nil }) else { return nil }
            return table.columns.map { byName[$0].map(JSONValue.init(parsed:)) ?? .null }
        }
        return nil
    }

    /// A key as a row's text: a string as it is, a whole number in digits.
    static func key(_ value: JSONValue) -> String {
        switch value {
        case .string(let text): return text
        case .number(let number) where number == number.rounded() && abs(number) < 1e18: return String(Int64(number))
        case .number(let number): return String(number)
        case .bool(let bool): return String(bool)
        default: return ""
        }
    }
}

extension JSONValue {
    /// A value as `JSONSerialization` reads it: taken across as it is, not
    /// parsed again.
    init(parsed value: Any) {
        switch value {
        case let text as String:
            self = .string(text)
            return
        case let values as [Any]:
            self = .array(values.map(JSONValue.init(parsed:)))
            return
        case let byName as [String: Any]:
            self = .object(byName.mapValues(JSONValue.init(parsed:)))
            return
        default:
            break
        }
        #if canImport(Darwin)
        if let number = value as? NSNumber {
            self = CFGetTypeID(number) == CFBooleanGetTypeID() ? .bool(number.boolValue) : .number(number.doubleValue)
            return
        }
        #else
        if type(of: value) == Bool.self, let bool = value as? Bool {
            self = .bool(bool)
            return
        }
        if let whole = value as? Int {
            self = .number(Double(whole))
            return
        }
        if let number = value as? Double {
            self = .number(number)
            return
        }
        #endif
        self = .null
    }
}
