import Foundation
import Testing

@testable import SilversideKit

/// The programs Silverside runs to their end: found in one way, and run with no pipe left to fill.
struct ExternalProgramTests {
    private let shell = URL(filePath: "/bin/sh")

    @Test func findsAProgramOnThePathOrByItsVariable() {
        let environment = ["PATH": "/nowhere:/bin"]
        #expect(ExternalProgram.find("sh", variable: "TEST_SH", environment: environment)?.path == "/bin/sh")
        #expect(ExternalProgram.find("no-such-program", variable: "TEST_SH", environment: environment) == nil)
        // The variable names another one, or none at all.
        var chosen = environment
        chosen["TEST_SH"] = "/bin/cat"
        #expect(ExternalProgram.find("sh", variable: "TEST_SH", environment: chosen)?.path == "/bin/cat")
        chosen["TEST_SH"] = "none"
        #expect(ExternalProgram.find("sh", variable: "TEST_SH", environment: chosen) == nil)
        chosen["TEST_SH"] = "/bin/no-such-program"
        #expect(ExternalProgram.find("sh", variable: "TEST_SH", environment: chosen) == nil)
    }

    @Test func givesTheStatusTheOutputAndTheErrors() throws {
        let ended = try ExternalProgram.run(shell, ["-c", "echo out; echo problem >&2; exit 3"])
        #expect(ended.status == 3 && ended.message == "problem\n")
        #expect(String(decoding: ended.output, as: UTF8.self) == "out\n")
        #expect(throws: (any Error).self) { try ExternalProgram.run(URL(filePath: "/bin/no-such-program"), []) }
    }

    /// More than a pipe holds, in every direction at once: 1 MB in, and out again on both pipes.
    @Test func noFullPipeStopsTheProgram() throws {
        let input = Data((0..<1_000_000).map { UInt8(truncatingIfNeeded: $0) })
        let ended = try ExternalProgram.run(shell, ["-c", "tee /dev/stderr"]) { try $0.write(contentsOf: input) }
        #expect(ended.status == 0 && ended.output == input && ended.errors == input)
    }

    /// A program that ends without reading its input ends the write, not this process.
    @Test func aProgramThatStopsReadingEndsTheWrite() throws {
        let input = Data(repeating: 1, count: 1_000_000)
        let ended = try ExternalProgram.run(shell, ["-c", "echo gone >&2; exit 2"]) {
            try $0.write(contentsOf: input)
        }
        #expect(ended.status == 2 && ended.message == "gone\n")
    }

    /// Without input, the program's standard input is empty, not this process's.
    @Test func withoutInputTheProgramReadsNothing() throws {
        let ended = try ExternalProgram.run(URL(filePath: "/bin/cat"), [])
        #expect(ended.status == 0 && ended.output.isEmpty)
    }
}
