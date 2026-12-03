import Foundation
import Testing

@testable import SilversideKit

/// A report file changed as JSON, so that the keys a change does not set stay.
struct ReportDocumentTests {
    private func makeReport() throws -> (report: RipReport, toc: TOC) {
        let (toc, _) = try makeDisc(trackSectors: [800, 900])
        let report = RipReport(
            drive: .init(vendor: "V", product: "P", revision: "1", readOffset: 6, offsetSource: "test"), secure: true,
            toc: toc, tracks: [], ctdb: .init(status: .verified))
        return (report, toc)
    }

    private func object(at file: URL) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    }

    /// A rip's disc.json: the report's keys are the file's own, with the edits beside them,
    /// and a key that this version does not know stays through every change.
    @Test func changesAReportsOwnFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "disc.json")
        let (report, _) = try makeReport()
        try report.write(to: file)
        try ReportDocument.change(at: file) { $0.root["laterVersion"] = ["kept": true] }
        #expect(try !ReportDocument(contentsOf: file).isManifest)

        try RipReport.accept(reportAt: file)
        try MetadataEdits(album: "Mine").save(inReportAt: file)
        try RipReport.saveNotes(
            "A note", of: report, at: file, hasAudio: true, history: RipHistory(directory: folder.appending(path: "H")))
        try RipReport.update(reportAt: file) { $0.secure = false }

        let read = try RipReport.read(from: file)
        #expect(read.accepted != nil && read.notes == "A note" && !read.secure)
        #expect(MetadataEdits.read(fromReportAt: file)?.album == "Mine")
        let root = try object(at: file)
        #expect((root["laterVersion"] as? [String: Bool]) == ["kept": true])
        #expect(root["ripReport"] == nil)
    }

    /// An archive manifest: the report's keys change under "ripReport", the edits stay
    /// beside it, and the manifest's own keys stay.
    @Test func changesAManifestsReport() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "manifest.json")
        let (report, toc) = try makeReport()
        let manifest: [String: Any] = [
            "archive": "kept", "toc": toc.ctdbTOCString, "ripReport": try ReportDocument.json(report),
        ]
        try JSONSerialization.data(withJSONObject: manifest).write(to: file)
        #expect(try ReportDocument(contentsOf: file).isManifest)
        #expect(RipIdentity(reportAt: file) == RipIdentity(report: report))

        try RipReport.accept(reportAt: file)
        try MetadataEdits(album: "Mine").save(inReportAt: file)
        try RipReport.saveNotes(
            "A note", of: report, at: file, hasAudio: true, history: RipHistory(directory: folder.appending(path: "H")))

        let read = try RipReport.read(from: file)
        #expect(read.accepted != nil && read.notes == "A note")
        #expect(MetadataEdits.read(fromReportAt: file)?.album == "Mine")
        let root = try object(at: file)
        let nested = try #require(root["ripReport"] as? [String: Any])
        #expect(nested["accepted"] != nil && nested["notes"] as? String == "A note" && nested["edits"] == nil)
        #expect(root["accepted"] == nil && root["notes"] == nil && root["edits"] != nil)
        #expect(root["archive"] as? String == "kept")

        // Notes taken away go from the report, and nothing else does.
        try RipReport.saveNotes(
            nil, of: read, at: file, hasAudio: true, history: RipHistory(directory: folder.appending(path: "H")))
        let cleared = try #require(try object(at: file)["ripReport"] as? [String: Any])
        #expect(cleared["notes"] == nil && cleared["accepted"] != nil)
    }

    /// A change of a file that is not there throws, and starts a new file only when asked.
    @Test func startsANewFileOnlyWhenAsked() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "disc.json")
        #expect(throws: (any Error).self) { try ReportDocument.change(at: file) { _ in } }
        #expect(!FileManager.default.fileExists(atPath: file.path))
        try MetadataEdits(album: "Mine").save(inReportAt: file)
        #expect(try ReportDocument(contentsOf: file).root.keys.sorted() == ["edits"])
    }
}
