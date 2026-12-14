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

    /// A lock that cannot be taken stops the change: the work does not run without it.
    @Test func doesNotRunTheWorkWithoutTheLock() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Store.json")
        var ran = false
        #expect(throws: StoreLockError.notLocked(url, code: EIO)) {
            try withStoreLock(for: url, lock: { _ in EIO }, { ran = true })
        }
        #expect(!ran)
        #expect("\(StoreLockError.notLocked(url, code: EIO))".contains("could not be locked"))
    }

    /// A signal ends the wait for the lock early: the wait starts again, and the work runs once.
    @Test func waitsAgainAfterASignal() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        var (tries, ran) = (0, 0)
        let interruptedTwice: (Int32) -> Int32 = { _ in
            tries += 1
            return tries < 3 ? EINTR : 0
        }
        try withStoreLock(for: folder.appending(path: "Store.json"), lock: interruptedTwice, { ran += 1 })
        #expect(tries == 3 && ran == 1)
    }

    /// A volume with no locks at all still saves, as it did before there was a lock.
    @Test func runsTheWorkOnAVolumeWithoutLocks() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Store.json")
        for code in [ENOTSUP, EOPNOTSUPP] {
            #expect(try withStoreLock(for: url, lock: { _ in code }, { 7 }) == 7)
        }
    }
}
