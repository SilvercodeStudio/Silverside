import Foundation

/// Finds an external program and runs it to its end: `lame`, `ffmpeg`, `osascript`. The
/// player's DTS decode streams through its own pipes instead (the app's `DTSPlayback`).
enum ExternalProgram {
    /// What a program left when it ended.
    struct Result {
        var status: Int32
        /// What it wrote to its standard output.
        var output: Data
        /// What it wrote to its standard error.
        var errors: Data

        /// Its errors as text.
        var message: String { String(decoding: errors, as: UTF8.self) }
    }

    /// The program `name`: on the PATH, or where Homebrew puts it. Nil if it is not installed.
    /// The environment variable `variable` can name another one, or with `none` act as if
    /// there were none, to try what people without it see.
    static func find(
        _ name: String, variable: String, environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        if let chosen = environment[variable], !chosen.isEmpty {
            guard chosen != "none", FileManager.default.isExecutableFile(atPath: chosen) else { return nil }
            return URL(filePath: chosen)
        }
        let path = environment["PATH"] ?? ""
        let folders = path.split(separator: ":").map(String.init) + ["/opt/homebrew/bin", "/usr/local/bin"]
        return folders.map { URL(filePath: $0).appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// Runs `program` to its end, and throws only if it does not start: the caller reads the
    /// status. `input` writes the program's standard input, which is empty without it. The
    /// input, the output, and the errors each have a thread, so that no full pipe can stop
    /// the program or this process.
    static func run(
        _ program: URL, _ arguments: [String], input: (@Sendable (FileHandle) throws -> Void)? = nil
    ) throws -> Result {
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        let standardInput = input.map { _ in Pipe() }
        process.standardInput = standardInput ?? FileHandle.nullDevice
        if let standardInput {
            // A write to a pipe whose reader has exited must fail, not end this whole process
            // with SIGPIPE (which Foundation's Pipe does not turn off).
            _ = fcntl(standardInput.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        }
        try process.run()

        let threads = DispatchGroup()
        if let input, let writer = standardInput?.fileHandleForWriting {
            threads.enter()
            Thread.detachNewThread {
                // A failed write means the program stopped reading: it has exited or is
                // about to, and its errors say why.
                try? input(writer)
                try? writer.close()
                threads.leave()
            }
        }
        let said = Collected()
        let errorReader = errors.fileHandleForReading
        threads.enter()
        Thread.detachNewThread {
            said.data = errorReader.readDataToEndOfFile()
            threads.leave()
        }
        let written = output.fileHandleForReading.readDataToEndOfFile()
        threads.wait()
        process.waitUntilExit()
        return Result(status: process.terminationStatus, output: written, errors: said.data)
    }

    /// What one thread read, for another.
    private final class Collected: @unchecked Sendable {
        private let lock = NSLock()
        private var collected = Data()

        var data: Data {
            get { lock.withLock { collected } }
            set { lock.withLock { collected = newValue } }
        }
    }
}
