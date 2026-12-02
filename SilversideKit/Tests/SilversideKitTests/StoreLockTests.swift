import Foundation
import Testing

@testable import SilversideKit

@Suite struct StoreLockTests {
    /// Changes of one store from many threads at once all count: each reads the file, adds
    /// one, and writes it, and without the lock some would read the same number.
    @Test func makesAReadAndItsWriteOneStep() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        // The store's folder is not there yet: the lock makes it.
        let url = folder.appending(path: "Stores/Count.json")
        DispatchQueue.concurrentPerform(iterations: 200) { _ in
            try? withStoreLock(for: url) {
                let count = (try? String(contentsOf: url, encoding: .utf8)).flatMap { Int($0) } ?? 0
                try Data(String(count + 1).utf8).write(to: url, options: .atomic)
            }
        }
        #expect(try String(contentsOf: url, encoding: .utf8) == "200")
    }

    /// The work's value and its error both come back, and an error leaves the lock free.
    @Test func givesBackTheValueAndTheError() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Store.json")
        #expect(throws: CocoaError.self) {
            try withStoreLock(for: url) { throw CocoaError(.fileReadCorruptFile) }
        }
        #expect(try withStoreLock(for: url) { 7 } == 7)
    }
}
