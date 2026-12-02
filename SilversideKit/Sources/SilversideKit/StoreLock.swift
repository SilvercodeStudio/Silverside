import Foundation

/// Runs `body` while this process holds the lock of the store file at `url`: the file
/// "<name>.lock" beside it, made with its folder if they are not there. A store reads its file
/// again inside, changes it, and writes it, so that two of Silverside's processes (the app and
/// the CLI, or two rips) do not lose each other's changes. The lock is for that short work
/// only: a rip's claim on its folder, which lasts the whole rip, is `RipFolder`'s.
func withStoreLock<T>(for url: URL, _ body: () throws -> T) throws -> T {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let lock = open(url.path + ".lock", O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
    guard lock >= 0 else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path]) }
    defer { close(lock) }
    // A signal can end the wait early: wait again.
    while flock(lock, LOCK_EX) != 0 && errno == EINTR {}
    defer { flock(lock, LOCK_UN) }
    return try body()
}
