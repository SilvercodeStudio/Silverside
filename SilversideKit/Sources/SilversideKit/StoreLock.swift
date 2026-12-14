import Foundation

/// Runs `body` while this process holds the lock of the store file at `url`: the file
/// "<name>.lock" beside it, made with its folder if they are not there. A store reads its file
/// again inside, changes it, and writes it, so that two of Silverside's processes (the app and
/// the CLI, or two rips) do not lose each other's changes. The lock is for that short work
/// only: a rip's claim on its folder, which lasts the whole rip, is `RipFolder`'s.
///
/// A lock that cannot be taken throws `StoreLockError`, and `body` does not run. The one
/// exception is a volume that has no locks at all: there `body` runs without one, since
/// otherwise nothing could be saved on it.
func withStoreLock<T>(for url: URL, _ body: () throws -> T) throws -> T {
    try withStoreLock(for: url, lock: { flock($0, LOCK_EX) == 0 ? 0 : errno }, body)
}

/// The same, with the call that takes the lock of an open file: it gives 0, or the error's
/// number. Tests give their own.
func withStoreLock<T>(for url: URL, lock take: (Int32) -> Int32, _ body: () throws -> T) throws -> T {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let lock = open(url.path + ".lock", O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
    guard lock >= 0 else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path]) }
    defer { close(lock) }
    // A signal can end the wait early: wait again.
    var failure = take(lock)
    while failure == EINTR { failure = take(lock) }
    guard failure == 0 || failure == ENOTSUP || failure == EOPNOTSUPP else {
        throw StoreLockError.notLocked(url, code: failure)
    }
    defer { flock(lock, LOCK_UN) }
    return try body()
}

enum StoreLockError: Error, Equatable, CustomStringConvertible {
    /// The store's lock could not be taken, so its file was not changed.
    case notLocked(URL, code: Int32)

    var description: String {
        switch self {
        case .notLocked(let url, let code):
            "\(url.path) could not be locked, so it was not changed: \(String(cString: strerror(code)))."
        }
    }
}
