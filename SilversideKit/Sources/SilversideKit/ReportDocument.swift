import Foundation

/// A report file as JSON, for a change that must keep the keys it does not set: the edits, a
/// later version's keys, an archive's own. A rip's disc.json and an album folder's report have
/// the report's keys with "edits" beside them; an archive manifest keeps the report under
/// "ripReport", among its own keys. A `RipReport` written whole would lose the others.
struct ReportDocument {
    /// Every key of the file.
    var root: [String: Any]

    /// A file with no keys yet.
    init() {
        root = [:]
    }

    init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    /// The file's data, read already. JSON that is not an object has no keys.
    init(data: Data) throws {
        root = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    /// True for an archive manifest, whose report is under "ripReport".
    var isManifest: Bool { root["ripReport"] is [String: Any] }

    /// The report's keys: a manifest's "ripReport", else the file's own.
    var report: [String: Any] {
        get { root["ripReport"] as? [String: Any] ?? root }
        set {
            if isManifest {
                root["ripReport"] = newValue
            } else {
                root = newValue
            }
        }
    }

    /// Writes the file in one step, so a reader never finds half of it.
    func write(to url: URL) throws {
        let data = try JSONSerialization.data(
            withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: url, options: .atomic)
    }

    /// Reads the file at `url`, changes it, and writes it. With `orNew`, a file that is not
    /// there, or is not JSON, starts with no keys.
    static func change(at url: URL, orNew: Bool = false, _ change: (inout ReportDocument) throws -> Void) throws {
        var document =
            orNew ? (try? ReportDocument(contentsOf: url)) ?? ReportDocument() : try ReportDocument(contentsOf: url)
        try change(&document)
        try document.write(to: url)
    }

    /// A value as a report file keeps it: its JSON, with dates in ISO 8601.
    static func json(_ value: some Encodable) throws -> Any {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try JSONSerialization.jsonObject(with: encoder.encode(value))
    }
}
