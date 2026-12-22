import AppKit
import Foundation
import Testing

@testable import SilversideKit

struct EncodingTests {
    /// A rip folder of a 2-track disc, disc 2 of a 2-disc release, with a cover. Disc 1 has
    /// 3 tracks, in a folder of its own beside it (`disc1`), with quieter audio.
    func makeRip(verified: Bool = true, disc1: Bool = false) throws -> (folder: URL, library: URL) {
        let root = FileManager.default.temporaryDirectory.appending(path: "SilversideTests-\(UUID())")
        let folder = root.appending(path: disc1 ? "rip1" : "rip")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let count = disc1 ? 3 : 2
        let toc = try TOC(audioTrackStarts: (0..<count).map { $0 * 75 }, leadOutLBA: count * 75)
        let samples = Array(AudioEncoderTests.samples.prefix(75 * 588)).map {
            // Disc 1 is about 12 dB quieter: each channel's value divided by 4.
            disc1
                ? UInt32(UInt16(bitPattern: Int16(bitPattern: UInt16($0 & 0xFFFF)) / 4)) | UInt32(
                    UInt16(bitPattern: Int16(bitPattern: UInt16($0 >> 16)) / 4)) << 16 : $0
        }
        for number in 1...count { try WAVFile.write(samples, to: folder.appending(path: "Track 0\(number).wav")) }
        try makeJPEG(width: 1400, height: 1400).write(to: folder)
        func track(_ position: Int, _ title: String) -> MusicBrainzRelease.Track {
            .init(
                position: position, number: String(position), title: title, length: 1000,
                artistCredit: [.init(name: "Grateful Dead")], recordingID: "rec\(position)")
        }
        let release = MusicBrainzRelease(
            id: "rel", title: "Saint of Circumstance: Giants Stadium · East Rutherford · NJ · 6/17/91",
            artistCredit: [.init(name: "Grateful Dead")], date: "2019-09-27", country: "XE", status: "Official",
            barcode: "603497852376", disambiguation: nil, labels: [], releaseGroup: nil,
            media: [
                .init(
                    position: 1, format: "CD", title: nil, discIDs: [],
                    tracks: [track(1, "A"), track(2, "B"), track(3, "C")]),
                .init(
                    position: 2, format: "CD", title: nil, discIDs: [],
                    tracks: [track(1, "Help on the Way >"), track(2, "Slipknot!")]),
            ], hasFrontCover: true)
        var report = RipReport(
            drive: .init(vendor: "V", product: "P", revision: "1", readOffset: 6, offsetSource: "test"), secure: true,
            toc: toc,
            tracks: (1...count).map {
                .init(
                    number: $0, file: "Track 0\($0).wav", startLBA: ($0 - 1) * 75, sectors: 75, preEmphasis: false,
                    accurateRip: verified || $0 == 1 ? .accurate : .notAccurate, ctdbConfidence: 0)
            }, ctdb: .init(status: verified ? .verified : .notVerified))
        report.tracks[0].isrc = "USRH11900001"
        report.release = release
        try report.write(to: folder.appending(path: "disc.json"))
        return (folder, root.appending(path: "library"))
    }

    @Test func encodesIntoTheLibraryLayout() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        #expect(disc.tracks.allSatisfy(\.isVerified) && disc.tracks[0].isrc == "USRH11900001")
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let album = "Grateful Dead/Saint of Circumstance- Giants Stadium · East Rutherford · NJ · 6-17-91"
        #expect(
            files.map { $0.path.replacingOccurrences(of: library.path + "/", with: "") } == [
                "\(album)/02-01 Help on the Way.flac", "\(album)/02-02 Slipknot!.flac",
            ])
        // The segue mark stays in the tag and leaves the file name, as the user's library has it.
        let tags = Dictionary(try FLACTags.read(files[0]).map { ($0.key, $0.value) }, uniquingKeysWith: { a, _ in a })
        #expect(tags["TITLE"] == "Help on the Way >" && tags["DISCNUMBER"] == "2" && tags["ISRC"] == "USRH11900001")
        // ReplayGain: the test rip's audio is noise, so it has a loudness; the album's covers both tracks.
        #expect(tags["REPLAYGAIN_TRACK_GAIN"]?.hasSuffix(" dB") == true && tags["REPLAYGAIN_ALBUM_PEAK"] != nil)
        #expect(tags["REPLAYGAIN_REFERENCE_LOUDNESS"] == "-18.00 LUFS")
        // The same pass measures the dynamics: noise has a DR, and the album's is the disc's.
        #expect(tags["DYNAMIC RANGE"].flatMap(Int.init) != nil && tags["ALBUM DYNAMIC RANGE"].flatMap(Int.init) != nil)
        #expect(try FLACTags.readFrontCover(files[0]).map { try EmbeddedCover(CoverImage(data: $0)).width } == 1000)
        #expect(FileManager.default.fileExists(atPath: library.appending(path: "\(album)/cover.jpg").path))
        #expect(throws: EncodingError.self) { try DiscEncoder(format: .flac).encode(disc, into: library) }
        var again = DiscEncoder(format: .flac)
        again.overwrites = true
        #expect(try again.encode(disc, into: library).count == 2)
    }

    /// A disc image: every track in one file, beside the library, checked, with a CUE sheet
    /// that names the one file and the album's tags.
    /// The lanes finish in any order, but the log names the files in the tracks' order.
    @Test func logsTheFilesInTrackOrder() throws {
        final class Lines: @unchecked Sendable {
            private let lock = NSLock()
            private var all = [String]()
            func append(_ line: String) { lock.withLock { all.append(line) } }
            var lines: [String] { lock.withLock { all } }
        }
        let (folder, library) = try makeRip(disc1: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        for _ in 0..<10 {
            try? FileManager.default.removeItem(at: library)
            let lines = Lines()
            var encoder = DiscEncoder(format: .flac)
            encoder.parallelTracks = 3
            encoder.log = { lines.append($0) }
            let files = try encoder.encode(try RippedDisc(folder: folder), into: library)
            #expect(lines.lines.filter { $0.hasSuffix(".flac") } == files.map(\.lastPathComponent))
        }
    }

    @Test func writesADiscImage() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let disc = try RippedDisc(folder: folder)
        let whole = try disc.tracks.flatMap { try WAVFile.read($0.file) }
        var encoder = DiscEncoder(format: .flac)
        encoder.images = root.appending(path: "images")
        let (_, record) = try encoder.encodeWithRecord(disc, into: library)
        let album = "Grateful Dead/Saint of Circumstance- Giants Stadium · East Rutherford · NJ · 6-17-91"
        let name = "Saint of Circumstance- Giants Stadium · East Rutherford · NJ · 6-17-91 (Disc 2)"
        let image = root.appending(path: "images/\(album)/\(name).flac")
        #expect(record?.image == image.path)
        #expect(try AudioEncoder.decode(image) == whole)
        let cue = try String(contentsOf: image.deletingPathExtension().appendingPathExtension("cue"), encoding: .utf8)
        #expect(cue.contains("FILE \"\(name).flac\" WAVE\n  TRACK 01 AUDIO"))
        #expect(cue.contains("  TRACK 02 AUDIO\n    TITLE \"Slipknot!\"") && cue.contains("INDEX 01 00:01:00"))
        let tags = Dictionary(try FLACTags.read(image).map { ($0.key, $0.value) }, uniquingKeysWith: { a, _ in a })
        #expect(tags["ALBUM"] == tags["TITLE"])
        #expect(tags["DISCNUMBER"] == "2")
        #expect(tags["CUESHEET"] == cue)
        #expect(tags["TRACKNUMBER"] == nil && tags["ISRC"] == nil)
        let report = try RipReport.read(from: library.appending(path: "\(album)/Rip Report (Disc 2).json"))
        #expect(report.encoding?.image == image.path)

        // A library in a lossy format gets a FLAC image; a WAV library, a WAV image.
        encoder.format = .aac
        encoder.overwrites = true
        #expect(try encoder.encodeWithRecord(disc, into: library).encoding?.image == image.path)
        encoder.format = .wav
        let wav = try #require(try encoder.encodeWithRecord(disc, into: library).encoding?.image)
        #expect(wav.hasSuffix(".wav"))
        #expect(try WAVFile.read(URL(filePath: wav)) == whole)
    }

    /// A box set's disc with its own sleeve: its files embed the sleeve, and the album folder
    /// keeps the set's cover beside "cover (Disc 2)". A library update can take the sleeve
    /// away, or give another.
    @Test func embedsADiscsOwnSleeve() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        try makeJPEG(width: 600, height: 600).write(to: folder, name: "cover (Disc 2)")
        let disc = try RippedDisc(folder: folder)
        #expect(disc.coverFile?.lastPathComponent == "cover (Disc 2).jpg")
        let (files, _) = try DiscEncoder(format: .flac).encodeWithRecord(disc, into: library)
        func embeddedWidth(_ file: URL) throws -> Int? {
            try FLACTags.readFrontCover(file).map { try EmbeddedCover(CoverImage(data: $0)).width }
        }
        #expect(try embeddedWidth(files[0]) == 600)
        let album = files[0].deletingLastPathComponent()
        #expect(FileManager.default.fileExists(atPath: album.appending(path: "cover (Disc 2).jpg").path))
        #expect(try CoverImage(data: Data(contentsOf: album.appending(path: "cover.jpg"))).data.count > 0)

        // The disc takes the set's cover again, then a sleeve of 300 pixels.
        let stores = (
            ReleaseEditsStore(url: root.appending(path: "edits.json")),
            ReleaseCoverStore(folder: root.appending(path: "covers"))
        )
        _ = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: folder.appending(path: "disc.json"), discCover: .remove, library: library,
            editsStore: stores.0, coverStore: stores.1)
        #expect(try embeddedWidth(files[0]) == 1000)
        #expect(CoverFiles.disc(2, in: album) == nil && CoverFiles.disc(2, in: folder) == nil)
        _ = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: folder.appending(path: "disc.json"), discCover: .set(try makeJPEG(width: 300, height: 300)),
            library: library, editsStore: stores.0, coverStore: stores.1)
        #expect(try embeddedWidth(files[0]) == 300)
        #expect(CoverFiles.disc(2, in: album) != nil && CoverFiles.disc(2, in: folder) != nil)
        // The rip's files go, its sleeve with them.
        try disc.deleteRipFiles()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    /// The lanes give the same files, in the tracks' order, however many there are.
    @Test func encodesTheSameOnOneLaneAndSeveral() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        var one = DiscEncoder(format: .flac)
        one.parallelTracks = 1
        let serial = try one.encode(disc, into: library)
        let bytes = try serial.map { try Data(contentsOf: $0) }
        var several = DiscEncoder(format: .flac)
        several.parallelTracks = 3
        several.overwrites = true
        let (files, record) = try several.encodeWithRecord(disc, into: library)
        #expect(files == serial)
        #expect(try files.map { try Data(contentsOf: $0) } == bytes)
        #expect(record?.files.map(\.track) == [1, 2] && (record?.seconds ?? -1) >= 0)
        #expect(DiscEncoder.defaultParallelTracks >= 2 && DiscEncoder.defaultParallelTracks <= 4)
    }

    /// A rip of some tracks only: each file is recorded and in the CUE sheet. The encoder once
    /// looked its jobs up by their track's index, not their place, and lost every track but one.
    @Test func recordsEveryTrackOfARipOfSomeTracks() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        var report = try RipReport.read(from: folder.appending(path: "disc.json"))
        report.tracks.removeFirst()
        try report.write(to: folder.appending(path: "disc.json"))
        try FileManager.default.removeItem(at: folder.appending(path: "Track 01.wav"))
        let (files, record) = try DiscEncoder(format: .flac).encodeWithRecord(RippedDisc(folder: folder), into: library)
        #expect(files.count == 1 && record?.files.map(\.track) == [2])
        let cue = try #require(
            FileManager.default.contentsOfDirectory(
                at: files[0].deletingLastPathComponent(), includingPropertiesForKeys: nil
            )
            .first { $0.pathExtension == "cue" })
        #expect(try String(contentsOf: cue, encoding: .utf8).contains("TRACK 02 AUDIO"))
    }

    /// The album folder's report says how the files were made: the format, the encoder and
    /// its settings, and each track's file; the Markdown says it too.
    @Test func recordsTheEncodingInTheAlbumFoldersReport() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        var encoder = DiscEncoder(format: .aac)
        encoder.aac.mode = .cbr
        encoder.aac.bitRate = 192
        let (files, record) = try encoder.encodeWithRecord(disc, into: library)
        let album = files[0].deletingLastPathComponent()
        let saved = try #require(try RipReport.read(from: album.appending(path: "Rip Report (Disc 2).json")).encoding)
        #expect(saved == record)
        #expect(saved.format == .aac && saved.encoder == "Apple AudioToolbox" && saved.mp3 == nil)
        #expect(saved.settingsText == "constant 192 kbit/s" && saved.folder == album.path)
        #expect(saved.files.map(\.track) == [1, 2] && saved.file(ofTrack: 2) == files[1].lastPathComponent)
        #expect(saved.replayGain?.tracks.map(\.track) == [1, 2] && saved.replayGain?.album != nil)
        #expect(try MP4Tags.read(files[0]).comments.contains { $0.key == "REPLAYGAIN_ALBUM_GAIN" })
        let markdown = try String(contentsOf: album.appending(path: "Rip Report (Disc 2).md"), encoding: .utf8)
        #expect(
            markdown.contains("## Encoding") && markdown.contains("AAC, by Apple AudioToolbox (constant 192 kbit/s)"))
        // The rip's own disc.json is the encoder's input, and stays as it was.
        #expect(try RipReport.read(from: folder.appending(path: "disc.json")).encoding == nil)
    }

    /// An archive manifest keeps its report under "ripReport", so the record goes in there.
    @Test func savesTheEncodingInsideAManifestsReport() throws {
        let (folder, _) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let report = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appending(path: "disc.json")))
        let manifest = folder.appending(path: "manifest.json")
        try JSONSerialization.data(withJSONObject: ["ripReport": report, "archive": "kept"]).write(to: manifest)
        let record = RipReport.Encoding(format: .flac, encoder: "Apple AudioToolbox", folder: "/x", files: [])
        try record.save(inReportAt: manifest)
        #expect(try RipReport.read(from: manifest).encoding?.format == .flac)
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? [String: Any]
        #expect(object?["archive"] as? String == "kept" && object?["encoding"] == nil)
    }

    /// A change to a manifest's report goes under "ripReport" too, where `RippedDisc` reads
    /// it, and the root gets no second copy that `RipReport.read` would prefer (review of 0.9).
    @Test func updatesTheReportInsideAManifest() throws {
        let (folder, _) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let file = folder.appending(path: "disc.json")
        let original = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let manifest: [String: Any] = [
            "toc": original["toc"]!, "release": original["release"]!, "ripReport": original, "archive": "kept",
        ]
        try JSONSerialization.data(withJSONObject: manifest).write(to: file)
        try RipReport.update(reportAt: file) {
            $0.dataTracks = [
                .init(number: 3, startLBA: 13100, file: "Track 03.iso", sectors: 300, mode: .mode1, crc32: "12345678")
            ]
        }
        #expect(try RipReport.read(from: file).dataTracks?.count == 1)
        #expect(try RippedDisc(folder: folder).report?.dataTracks?.count == 1)
        let updated = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let nested = try #require(updated["ripReport"] as? [String: Any])
        #expect((nested["dataTracks"] as? [[String: Any]])?.count == 1)
        #expect(updated["dataTracks"] == nil && updated["archive"] as? String == "kept")
    }

    @Test func putsTheReportInTheAlbumFolderAndDeletesOnlyTheRipsFiles() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let report = files[0].deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json")
        #expect(try RipReport.read(from: report).toc == disc.toc.ctdbTOCString)

        // Another file in the folder keeps the folder; the rip's own files go.
        try Data("mine".utf8).write(to: folder.appending(path: "notes.txt"))
        try disc.deleteRipFiles()
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["notes.txt"])
        try FileManager.default.removeItem(at: folder.appending(path: "notes.txt"))
        let (second, secondLibrary) = try makeRip()
        defer { try? FileManager.default.removeItem(at: second.deletingLastPathComponent()) }
        let secondDisc = try RippedDisc(folder: second)
        _ = try DiscEncoder(format: .flac).encode(secondDisc, into: secondLibrary)
        try secondDisc.deleteRipFiles()
        #expect(!FileManager.default.fileExists(atPath: second.path))
    }

    /// The rip's report lists the files it wrote: only those go, so the user's own files in
    /// the folder stay. The other artwork is copied to the album folder before that.
    @Test func deletesOnlyTheFilesTheRipListed() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let artwork = folder.appending(path: "Artwork", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: artwork, withIntermediateDirectories: true)
        try Data([0xFF, 0xD8, 0xFF, 0xE0]).write(to: artwork.appending(path: "back.jpg"))
        // The user's own files, which the rip did not write.
        try Data("mine".utf8).write(to: artwork.appending(path: "scan.jpg"))
        try Data("mine".utf8).write(to: folder.appending(path: "cover.png"))
        var report = try RipReport.read(from: folder.appending(path: "disc.json"))
        report.files = ["Track 01.wav", "Track 02.wav", "disc.json", "Rip Report.md", "cover.jpg", "Artwork/back.jpg"]
        try report.write(to: folder.appending(path: "disc.json"))
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let album = files[0].deletingLastPathComponent()
        #expect(FileManager.default.fileExists(atPath: album.appending(path: "Artwork/back.jpg").path))
        try disc.deleteRipFiles()
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)) == ["Artwork", "cover.png"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: artwork.path) == ["scan.jpg"])
    }

    /// A cover the rip found in its folder already (from an earlier attempt) is not in its
    /// list, but the album folder has the same file: it goes, and so does the folder. A file
    /// of the user's that the album folder does not have stays.
    @Test func deletesTheCopiesThatTheAlbumFolderKeeps() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let album = files[0].deletingLastPathComponent()
        let artwork = folder.appending(path: "Artwork", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: artwork, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: album.appending(path: "Artwork"), withIntermediateDirectories: true)
        for place in [artwork, album.appending(path: "Artwork")] {
            try Data([0xFF, 0xD8, 0xFF, 0xE0]).write(to: place.appending(path: "front-01.jpg"))
        }
        try Data("mine".utf8).write(to: folder.appending(path: "notes.txt"))
        try disc.deleteRipFiles(albumFolder: album)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["notes.txt"])
        #expect(FileManager.default.fileExists(atPath: album.appending(path: "Artwork/front-01.jpg").path))
        try FileManager.default.removeItem(at: folder.appending(path: "notes.txt"))
        try Data([0xFF, 0xD8, 0xFF, 0xE0]).write(to: folder.appending(path: "cover (old).jpg"))
        try FileManager.default.copyItem(
            at: folder.appending(path: "cover (old).jpg"), to: album.appending(path: "cover (old).jpg"))
        try disc.deleteRipFiles(albumFolder: album)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    /// An album folder that is the rip's folder, or inside it, would lose its files with the
    /// rip's: nothing goes.
    @Test func keepsARipThatTheAlbumFolderOverlaps() throws {
        let (folder, _) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let before = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        for album in [folder, folder.appending(path: "Album"), folder.deletingLastPathComponent()] {
            #expect(try !disc.deleteRipFiles(albumFolder: album))
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == before)
    }

    /// A file that exists stops the encoding before any file is written.
    @Test func checksEveryFileBeforeWritingAny() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        try FileManager.default.removeItem(at: files[1])
        #expect(throws: EncodingError.exists(files[0])) { try DiscEncoder(format: .flac).encode(disc, into: library) }
        #expect(!FileManager.default.fileExists(atPath: files[1].path))
    }

    @Test func refusesUnverifiedTracks() throws {
        let (folder, library) = try makeRip(verified: false)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        #expect(throws: EncodingError.notVerified(track: 2)) {
            try DiscEncoder(format: .flac).encode(disc, into: library)
        }
        var encoder = DiscEncoder(format: .alac)
        encoder.allowsUnverified = true
        #expect(try encoder.encode(disc, into: library).count == 2)
    }

    /// *The 1968 Demos*: three tracks that no repair could prove, which the user listened to
    /// and accepted. The rip is encoded as a verified one is, can go once encoded, and its
    /// reports say it was accepted.
    @Test func encodesARipAcceptedAsItIs() throws {
        let (folder, library) = try makeRip(verified: false)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let report = folder.appending(path: "disc.json")
        try Data().write(to: folder.appending(path: "Rip Report.md"))
        #expect(try !RippedDisc(folder: folder).isFinished && RipReport.read(from: report).advice != nil)
        try RipReport.accept(reportAt: report, date: Date(timeIntervalSince1970: 1_800_000_000.7))
        let accepted = try RipReport.read(from: report)
        #expect(accepted.accepted == Date(timeIntervalSince1970: 1_800_000_000) && !accepted.isVerified)
        #expect(accepted.unverifiedTracks == [2] && accepted.advice == nil)
        let markdown = try String(contentsOf: folder.appending(path: "Rip Report.md"), encoding: .utf8)
        #expect(
            markdown.contains("Accepted as-is 2027-01-15T08:00:00Z") && markdown.contains("track 2 is not verified"))
        let disc = try RippedDisc(folder: folder)
        #expect(disc.isAccepted && disc.isFinished)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        #expect(files.count == 2)
        let album = try RipReport.read(
            from: files[0].deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json"))
        #expect(album.accepted != nil)
    }
}

extension EncodingTests {
    /// A solid-colour PNG of the given size, a real image that the cover scaler can decode.
    static func png(width: Int, height: Int, gray: CGFloat) -> CoverImage {
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            NSColor(white: gray, alpha: 1).setFill()
            rect.fill()
            return true
        }
        let tiff = image.tiffRepresentation!
        return CoverImage(data: NSBitmapImageRep(data: tiff)!.representation(using: .png, properties: [:])!)
    }

    /// A new cover after the rip goes into the rip's folder, the album's, the tags of every
    /// encoded file (the other tags kept), and the store for the release; the archive's
    /// cover put back is not kept for the release.
    @Test func retagsAnEncodedAlbumWithANewCover() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let album = files[0].deletingLastPathComponent()
        let before = try FLACTags.read(files[0])
        let store = ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers"))
        let cover = Self.png(width: 300, height: 300, gray: 0.5)
        var encoder = DiscEncoder(format: .flac)
        encoder.replayGain = true
        // The store under test is not the default one, so the kept cover is checked by hand.
        // The rip's disc.json has no encoding record (the encoder was called directly), so the
        // album folder is found through the library, as for a rip encoded from the terminal.
        let written = try encoder.retag(
            reportAt: folder.appending(path: "disc.json"), cover: cover, remember: false, library: library)
        #expect(written == files)
        #expect(try Data(contentsOf: folder.appending(path: "cover.png")) == cover.data)
        #expect(try Data(contentsOf: album.appending(path: "cover.png")) == cover.data)
        #expect(!FileManager.default.fileExists(atPath: album.appending(path: "cover.jpg").path))
        let embedded = try #require(try FLACTags.readFrontCover(files[0]))
        #expect(CoverImage(data: embedded).fileExtension == "png")
        // Every tag is as it was: the names, the credits, and the ReplayGain values.
        let after = try FLACTags.read(files[0])
        #expect(after.map { "\($0.key)=\($0.value)" } == before.map { "\($0.key)=\($0.value)" })
        try store.remember(cover, forReleaseID: "rel-1", fromDisc: nil)
        #expect(store.cover(forReleaseID: "rel-1") == cover)
        try store.remember(Self.png(width: 10, height: 10, gray: 0.2), forReleaseID: "rel-1", fromDisc: nil)
        #expect(store.cover(forReleaseID: "rel-1")?.data.count ?? 0 < cover.data.count)
        try store.forget(releaseID: "rel-1")
        #expect(store.cover(forReleaseID: "rel-1") == nil)

        // A cover kept from this rip names its disc; one chosen for the whole set names none.
        let report = try RipReport.read(from: folder.appending(path: "disc.json"))
        let release = try #require(report.release)
        for forWholeSet in [false, true] {
            try encoder.updateLibrary(
                reportAt: folder.appending(path: "disc.json"), cover: cover, forWholeSet: forWholeSet,
                library: library, coverStore: store)
            #expect(store.cover(forReleaseID: release.id) == cover)
            #expect(store.coverSource(forReleaseID: release.id) == (forWholeSet ? nil : report.toc))
        }
    }

    /// A library update after the album was renamed: the folder moves, the tags and the CUE
    /// sheet say the new name, the album report follows with its record, and the rip's
    /// disc.json keeps the merged edits.
    @Test func updatesTheLibraryAfterTheAlbumIsRenamed() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let oldAlbum = files[0].deletingLastPathComponent()
        let releaseID = try #require(disc.release?.id)
        let edits = ReleaseEditsStore(url: folder.deletingLastPathComponent().appending(path: "edits.json"))
        try edits.remember(MetadataEdits(album: "Giants Stadium 1991"), forReleaseID: releaseID)
        let update = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: folder.appending(path: "disc.json"), library: library, editsStore: edits,
            coverStore: ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers")))
        let newAlbum = library.appending(path: "Grateful Dead/Giants Stadium 1991")
        #expect(update.albumFolder?.standardizedFileURL == newAlbum.standardizedFileURL && update.renamed == 1)
        #expect(!FileManager.default.fileExists(atPath: oldAlbum.path))
        #expect(update.files.map(\.lastPathComponent) == files.map(\.lastPathComponent))
        let tags = Dictionary(
            try FLACTags.read(update.files[0]).map { ($0.key, $0.value) }, uniquingKeysWith: { a, _ in a })
        #expect(tags["ALBUM"] == "Giants Stadium 1991" && tags["TITLE"] == "Help on the Way >")
        #expect(tags["REPLAYGAIN_TRACK_GAIN"] != nil)
        let contents = try FileManager.default.contentsOfDirectory(atPath: newAlbum.path)
        #expect(
            contents.contains("Giants Stadium 1991 (Disc 2).cue")
                && !contents.contains { $0.hasPrefix("Saint") && $0.hasSuffix(".cue") })
        let saved = try RipReport.read(from: newAlbum.appending(path: "Rip Report (Disc 2).json"))
        #expect(saved.encoding?.folder == newAlbum.path)
        #expect(MetadataEdits.read(fromDiscJSONOf: folder)?.album == "Giants Stadium 1991")
        // A second update changes nothing.
        let again = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: folder.appending(path: "disc.json"), library: library, editsStore: edits,
            coverStore: ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers")))
        #expect(again.renamed == 0 && again.files == update.files)
    }

    /// A library update keeps the tags that another program added, in FLAC and in MP4, and
    /// takes out a key that Silverside wrote last and has no value for now. A second update
    /// leaves the files alone.
    @Test(arguments: [AudioFormat.flac, .alac])
    func keepsTagsThatAnotherProgramAdded(format: AudioFormat) throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: format).encode(disc, into: library)
        let albumReport = files[0].deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json")
        let record = try #require(try RipReport.read(from: albumReport).encoding?.tagKeys)
        #expect(record.contains("BARCODE") && record.contains("TITLE") && !record.contains("GENRE"))

        // Another program's tags.
        let added: [(key: String, value: String)] = [("GENRE", "Rock"), ("ORIGINALDATE", "1991-06-17")]
        let data = try Data(contentsOf: files[0])
        try
            (format == .flac
            ? FLACTags.updating(data, comments: try FLACTags.read(files[0]) + added + [("mood", "Mellow")], cover: nil)
            : MP4Tags.updating(data, removing: [], adding: added, cover: nil)).write(to: files[0])
        // The release has no barcode any more, and the album has a new name.
        var report = try RipReport.read(from: folder.appending(path: "disc.json"))
        report.release?.barcode = nil
        try report.write(to: folder.appending(path: "disc.json"))
        let edits = ReleaseEditsStore(url: folder.deletingLastPathComponent().appending(path: "edits.json"))
        try edits.remember(MetadataEdits(album: "Giants Stadium 1991"), forReleaseID: "rel")
        func update() throws -> URL {
            try DiscEncoder(format: format).updateLibrary(
                reportAt: folder.appending(path: "disc.json"), library: library, editsStore: edits,
                coverStore: ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers"))
            ).files[0]
        }
        let file = try update()
        let tags = try format == .flac ? FLACTags.read(file) : MP4Tags.read(file, every: true).comments
        func value(_ key: String) -> String? { tags.first { $0.key == key }?.value }
        #expect(value("ALBUM") == "Giants Stadium 1991" && value("TITLE") == "Help on the Way >")
        #expect(value("GENRE") == "Rock" && value("ORIGINALDATE") == "1991-06-17")
        #expect(value("BARCODE") == nil)
        if format == .flac { #expect(value("mood") == "Mellow") }
        let cover = try format == .flac ? FLACTags.readFrontCover(file) : MP4Tags.read(file).cover
        #expect(cover != nil)

        let modified = try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        #expect(try update() == file)
        #expect(try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate == modified)
    }

    /// An album encoded before 0.9.9 has no record of the keys Silverside wrote. When its album
    /// artist and a track's artist are edited, the old artists' sort names and MusicBrainz IDs
    /// go, in FLAC and in MP4: a typed artist has none. Another program's tags stay.
    @Test(arguments: [AudioFormat.flac, .alac])
    func dropsTheOldArtistsIDsFromAnAlbumWithNoRecord(format: AudioFormat) throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let discJSON = folder.appending(path: "disc.json")
        // MusicBrainz's credits, with the artist's ID and sort name.
        var report = try RipReport.read(from: discJSON)
        let credit = [MusicBrainzRelease.Credit(name: "Grateful Dead", artistID: "gd", sortName: "Grateful Dead")]
        var release = try #require(report.release)
        release.artistCredit = credit
        for medium in release.media.indices {
            for track in release.media[medium].tracks.indices {
                release.media[medium].tracks[track].artistCredit = credit
            }
        }
        report.release = release
        try report.write(to: discJSON)
        let files = try DiscEncoder(format: format).encode(try RippedDisc(folder: folder), into: library)
        func tags(_ file: URL) throws -> [(key: String, value: String)] {
            try format == .flac ? FLACTags.read(file) : MP4Tags.read(file, every: true).comments
        }
        let written = Set(try tags(files[0]).map { $0.key.uppercased() })
        #expect(written.isSuperset(of: TagMerge.creditKeys))

        // As 0.9.8 left it: no record of the keys, and another program's genre.
        let albumReport = files[0].deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json")
        for file in [discJSON, albumReport] {
            var old = try RipReport.read(from: file)
            old.encoding?.tagKeys = nil
            try old.write(to: file)
        }
        let data = try Data(contentsOf: files[0])
        try
            (format == .flac
            ? FLACTags.updating(data, comments: try FLACTags.read(files[0]) + [("GENRE", "Rock")], cover: nil)
            : MP4Tags.updating(data, removing: [], adding: [("GENRE", "Rock")], cover: nil)).write(to: files[0])

        let edits = ReleaseEditsStore(url: folder.deletingLastPathComponent().appending(path: "edits.json"))
        try edits.remember(MetadataEdits(albumArtist: "The Grateful Dead"), forReleaseID: "rel")
        try MetadataEdits(tracks: [1: .init(artist: "Bob Weir")]).save(inDiscJSONOf: folder)
        let file = try DiscEncoder(format: format).updateLibrary(
            reportAt: discJSON, library: library, editsStore: edits,
            coverStore: ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers"))
        ).files[0]
        let updated = try tags(file)
        func value(_ key: String) -> String? { updated.first { $0.key.uppercased() == key }?.value }
        #expect(value("ALBUMARTIST") == "The Grateful Dead" && value("ARTIST") == "Bob Weir")
        #expect(Set(updated.map { $0.key.uppercased() }).isDisjoint(with: TagMerge.creditKeys))
        #expect(value("GENRE") == "Rock")
    }

    /// The user's genre replaces the one in an encoded file, and without it MusicBrainz's comes back.
    @Test func updatesTheGenreInTheFiles() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let discJSON = folder.appending(path: "disc.json")
        try RipReport.update(reportAt: discJSON) { $0.release?.genre = "Big Band" }
        _ = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let id = try #require(try RipReport.read(from: discJSON).release?.id)
        let edits = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        func genres() throws -> [String] {
            let update = try DiscEncoder(format: .flac).updateLibrary(
                reportAt: discJSON, library: library, editsStore: edits,
                coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")))
            return try FLACTags.read(try #require(update.files.first)).filter { $0.key == "GENRE" }.map(\.value)
        }
        #expect(try genres() == ["Big Band"])
        try edits.remember(MetadataEdits(genre: "Jazz"), forReleaseID: id)
        #expect(try genres() == ["Jazz"])
        try edits.remember(MetadataEdits(), forReleaseID: id)
        try MetadataEdits().save(inReportAt: discJSON)
        #expect(try genres() == ["Big Band"])
    }

    /// *American Beauty*: the deluxe edition's disc 1 and the single-disc edition, encoded into
    /// one album folder while they had one name. Renaming this rip's album moves its files only:
    /// the other edition keeps its folder, report, files, CUE sheet, and cover.
    @Test func renamesOneEditionOutOfAFolderAnotherShares() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let disc = try RippedDisc(folder: folder)
        let files = try DiscEncoder(format: .flac).encode(disc, into: library)
        let oldAlbum = files[0].deletingLastPathComponent()
        let releaseID = try #require(disc.release?.id)
        // The other edition: a report of another release, its file, and its CUE sheet.
        var other = try RipReport.read(from: oldAlbum.appending(path: "Rip Report (Disc 2).json"))
        other.release?.id = "other-edition"
        // It shares this rip's first file, which must stay for it.
        other.encoding?.files = [
            .init(track: 1, file: "01-01 Other.flac"), .init(track: 2, file: files[0].lastPathComponent),
        ]
        try other.write(to: oldAlbum.appending(path: "Rip Report (Disc 1).json"))
        try Data("x".utf8).write(to: oldAlbum.appending(path: "01-01 Other.flac"))
        try Data("FILE \"01-01 Other.flac\" WAVE\n".utf8).write(to: oldAlbum.appending(path: "Other (Disc 1).cue"))
        try makeJPEG(width: 10, height: 10).write(to: oldAlbum)

        let edits = ReleaseEditsStore(url: folder.deletingLastPathComponent().appending(path: "edits.json"))
        try edits.remember(MetadataEdits(album: "Giants Stadium 1991"), forReleaseID: releaseID)
        let update = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: folder.appending(path: "disc.json"), library: library, editsStore: edits,
            coverStore: ReleaseCoverStore(folder: folder.deletingLastPathComponent().appending(path: "covers")))
        let newAlbum = library.appending(path: "Grateful Dead/Giants Stadium 1991")
        #expect(update.albumFolder?.standardizedFileURL == newAlbum.standardizedFileURL)
        let moved = try FileManager.default.contentsOfDirectory(atPath: newAlbum.path)
        let stayed = try FileManager.default.contentsOfDirectory(atPath: oldAlbum.path)
        #expect(Set(moved).isSuperset(of: files.map(\.lastPathComponent)))
        #expect(moved.contains("Rip Report (Disc 2).json") && moved.contains("Giants Stadium 1991 (Disc 2).cue"))
        #expect(moved.contains("cover.jpg") && stayed.contains("cover.jpg"))
        #expect(
            Set(stayed).isSuperset(of: ["Rip Report (Disc 1).json", "01-01 Other.flac", "Other (Disc 1).cue"]))
        #expect(Set(stayed.filter { $0.hasSuffix(".flac") }) == ["01-01 Other.flac", files[0].lastPathComponent])
        #expect(!stayed.contains("Rip Report (Disc 2).json") && stayed.filter { $0.hasSuffix(".cue") }.count == 1)
    }

    /// The album of a multi-disc release is the whole release: until every disc is encoded,
    /// each disc's album gain is its own; the last disc takes the gain over every disc, and
    /// the discs encoded before it are written again with it.
    @Test func gainsTheAlbumOverEveryDiscOfASet() throws {
        let (folder2, library) = try makeRip()
        let root = folder2.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let (folder1, _) = try makeRip(disc1: true)
        defer { try? FileManager.default.removeItem(at: folder1.deletingLastPathComponent()) }
        let encoder = DiscEncoder(format: .flac)
        let (files2, record2) = try encoder.encodeWithRecord(try RippedDisc(folder: folder2), into: library)
        let gain2 = try #require(record2?.replayGain)
        #expect(gain2.release == nil && gain2.histogram != nil)
        let dynamics2 = try #require(record2?.dynamics)
        #expect(dynamics2.release == nil && dynamics2.dynamicRange != nil)
        func albumGain(_ file: URL) throws -> String? {
            try FLACTags.read(file).first { $0.key == "REPLAYGAIN_ALBUM_GAIN" }?.value
        }
        #expect(try albumGain(files2[0]) == gain2.album?.gainText)
        // The set view says that the whole set's gain waits for disc 1.
        let release = try #require(try RippedDisc(folder: folder2).release)
        let albumFolder = files2[0].deletingLastPathComponent()
        let waiting = try #require(RipSet.replayGain(of: release, folders: [root, albumFolder]))
        #expect(waiting.whole == nil && waiting.discs.count == 1)
        #expect(waiting.text.hasPrefix("Each disc has its own album gain until both are encoded (1 so far): disc 2 "))

        let (files1, record1) = try encoder.encodeWithRecord(try RippedDisc(folder: folder1), into: library)
        let gain1 = try #require(record1?.replayGain)
        let whole = try #require(gain1.release)
        #expect(
            gain1.releaseDiscs == 2 && files1[0].deletingLastPathComponent() == files2[0].deletingLastPathComponent())
        // Disc 1 is quieter, so the whole album lies between the two discs.
        let (quiet, loud) = (try #require(gain1.album).loudness, try #require(gain2.album).loudness)
        #expect(quiet < whole.loudness && whole.loudness < loud)
        #expect(try albumGain(files1[0]) == whole.gainText && albumGain(files2[1]) == whole.gainText)
        let album = files1[0].deletingLastPathComponent()
        let saved2 = try RipReport.read(from: album.appending(path: "Rip Report (Disc 2).json"))
        #expect(saved2.encoding?.replayGain?.release == whole && saved2.encoding?.replayGain?.album == gain2.album)
        let markdown = try String(contentsOf: album.appending(path: "Rip Report (Disc 2).md"), encoding: .utf8)
        #expect(markdown.contains("the album, both discs, is \(whole.loudnessText)"))
        // The dynamics over both discs: in both reports; the tags keep each disc's own DR.
        let wholeDynamics = try #require(record1?.dynamics?.release)
        #expect(wholeDynamics.discs == 2 && saved2.encoding?.dynamics?.release == wholeDynamics)
        #expect(markdown.contains("the album, both discs, has DR"))
        let tags2 = try FLACTags.read(files2[1])
        #expect(tags2.first { $0.key == "ALBUM DYNAMIC RANGE" }?.value == dynamics2.dynamicRange.map { "\($0)" })
        let done = try #require(RipSet.replayGain(of: release, folders: [album]))
        #expect(done.whole == whole && done.discs.count == 2)
        #expect(done.text.hasPrefix("Album gain over both discs: \(whole.gainText), peak "))
        #expect(done.text.contains("On its own, disc 1 \(try #require(gain1.album).gainText) and disc 2 "))

        // A record from before histograms were kept is measured from its files.
        var old = try #require(saved2.encoding)
        old.replayGain?.histogram = nil
        old.replayGain?.release = nil
        try old.save(inReportAt: album.appending(path: "Rip Report (Disc 2).json"))
        let again = DiscEncoder.releaseGain(
            of: try #require(saved2.release), in: album, disc: (1, try #require(gain1.histogram)))
        #expect(abs((again?.values.loudness ?? 0) - whole.loudness) < 0.01 && again?.discs == 2)
        let measured = try RipReport.read(from: album.appending(path: "Rip Report (Disc 2).json"))
        #expect(measured.encoding?.replayGain?.histogram == gain2.histogram)
    }

    /// A track's title changed after the encoding, in the album folder's report (the rip's
    /// files are gone): the library update renames that track's file and writes its tags,
    /// and leaves the other file as it was.
    @Test func renamesOneTrackAfterTheRip() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let album = files[0].deletingLastPathComponent()
        let report = album.appending(path: "Rip Report (Disc 2).json")
        func inode(_ file: URL) throws -> Int? {
            try FileManager.default.attributesOfItem(atPath: file.path)[.systemFileNumber] as? Int
        }
        let before = try inode(files[1])
        try MetadataEdits(tracks: [1: .init(title: "Help on the Way (Live)")]).save(inReportAt: report)
        let store = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        let release = try #require(try RipReport.read(from: report).release)
        #expect(MetadataEdits.current(forReportAt: report, release: release, store: store).tracks[1]?.title != nil)
        let update = try DiscEncoder(format: .flac).updateLibrary(
            reportAt: report, library: library, editsStore: store,
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")))
        #expect(update.renamed == 1)
        #expect(update.files.map(\.lastPathComponent) == ["02-01 Help on the Way (Live).flac", "02-02 Slipknot!.flac"])
        #expect(
            try FLACTags.read(update.files[0]).contains { $0.key == "TITLE" && $0.value == "Help on the Way (Live)" })
        #expect(try inode(update.files[1]) == before)
        let saved = try RipReport.read(from: report)
        #expect(saved.encoding?.file(ofTrack: 1) == "02-01 Help on the Way (Live).flac")
    }

    /// Change Release: disc 2 of a 2-disc release becomes a 1-disc edition with other names.
    /// The files, the album folder, the CUE sheet, and the album's report take the new names;
    /// the rip's own edits go, and the choice is kept for the disc.
    @Test func changesTheReleaseOfAnEncodedRip() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let oldAlbum = files[0].deletingLastPathComponent()
        let discJSON = folder.appending(path: "disc.json")
        try MetadataEdits(tracks: [1: .init(title: "Help on the Way (Live)")]).save(inReportAt: discJSON)
        let toc = try TOC(ctdbTOCString: try RipReport.read(from: discJSON).toc)
        var single = try #require(try RipReport.read(from: discJSON).release)
        single.id = "single"
        single.title = "Giants Stadium 1991"
        single.barcode = "081227900000"
        single.media = [single.media[1]]
        single.media[0].position = 1
        single.media[0].discIDs = [toc.musicBrainzDiscID]
        let choices = ReleaseChoiceStore(url: root.appending(path: "choices.json"))

        let update = try DiscEncoder(format: .flac).changeRelease(
            reportAt: discJSON, to: single, library: library,
            editsStore: ReleaseEditsStore(url: root.appending(path: "edits.json")),
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")), choiceStore: choices)
        let album = library.appending(path: "Grateful Dead/Giants Stadium 1991")
        #expect(update.albumFolder?.standardizedFileURL == album.standardizedFileURL)
        #expect(update.report == discJSON && !FileManager.default.fileExists(atPath: oldAlbum.path))
        let contents = Set(try FileManager.default.contentsOfDirectory(atPath: album.path))
        #expect(contents.isSuperset(of: ["Rip Report.json", "Rip Report.md", "Giants Stadium 1991.cue", "cover.jpg"]))
        #expect(!contents.contains { $0.contains("(Disc 2)") })
        #expect(update.files.map(\.lastPathComponent) == ["01 Help on the Way.flac", "02 Slipknot!.flac"])
        let tags = try FLACTags.read(update.files[0])
        #expect(tags.contains { $0.key == "MUSICBRAINZ_ALBUMID" && $0.value == "single" })
        #expect(tags.contains { $0.key == "ALBUM" && $0.value == "Giants Stadium 1991" })
        #expect(tags.contains { $0.key == "TITLE" && $0.value == "Help on the Way >" })
        #expect(
            try RipReport.read(from: discJSON).release?.id == "single"
                && MetadataEdits.read(fromDiscJSONOf: folder) == nil)
        let albumReport = try RipReport.read(from: album.appending(path: "Rip Report.json"))
        #expect(albumReport.release?.id == "single" && albumReport.encoding?.folder == album.path)
        #expect(choices.choices(forDiscID: toc.musicBrainzDiscID) == ["single"])
    }

    /// A disc put in a custom set after its rip keeps the names typed for its tracks; the album's
    /// names are the set's.
    @Test func keepsTheTrackNamesOfADiscPutInACustomSet() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let discJSON = folder.appending(path: "disc.json")
        try MetadataEdits(album: "Old Album", tracks: [1: .init(title: "Typed Title")]).save(inReportAt: discJSON)
        let toc = try TOC(ctdbTOCString: try RipReport.read(from: discJSON).toc)
        var set = CustomSet(title: "Seven Classic LPs", artist: "Dave Brubeck", discCount: 4)
        set.put(toc, at: 2, namedAs: .manual(toc: toc))
        let update = try DiscEncoder(format: .flac).changeRelease(
            reportAt: discJSON, to: set.release, keepingTrackEdits: true, library: library,
            editsStore: ReleaseEditsStore(url: root.appending(path: "edits.json")),
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")),
            choiceStore: ReleaseChoiceStore(url: root.appending(path: "choices.json")))
        #expect(MetadataEdits.read(fromDiscJSONOf: folder) == MetadataEdits(tracks: [1: .init(title: "Typed Title")]))
        #expect(try RipReport.read(from: discJSON).discPosition == 2)
        #expect(update.files.isEmpty || update.files[0].lastPathComponent.contains("Typed Title"))
    }

    /// Two editions named alike (*Bitches Brew*, the 1992 CD and the 2015 box): the second is not
    /// put in the first one's folder without asking, and the name offered for it is the
    /// album's with its year, or else its date when that name is taken too.
    @Test func keepsAnotherReleaseOutOfTheAlbumFolder() throws {
        let (folder, library) = try makeRip()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        var encoder = DiscEncoder(format: .flac)
        let disc = try RippedDisc(folder: folder)
        let title = try #require(disc.release?.title)

        // The other edition's rip, in the folder this disc's files would go into.
        func putOtherRelease(in album: URL, id: String) throws {
            var other = try RipReport.read(from: folder.appending(path: "disc.json"))
            other.release?.id = id
            other.release?.date = "1992-11-12"
            other.release?.country = "GB"
            try FileManager.default.createDirectory(at: album, withIntermediateDirectories: true)
            try other.write(to: album.appending(path: "Rip Report (Disc 2).json"))
        }
        #expect(try encoder.sharedAlbumFolder(disc, into: library) == nil)
        let planned = try encoder.plannedFiles(disc, into: library)[0].deletingLastPathComponent()
        try putOtherRelease(in: planned, id: "other")

        let shared = try #require(try encoder.sharedAlbumFolder(disc, into: library))
        #expect(shared.folder.standardizedFileURL == planned.standardizedFileURL)
        #expect(shared.other.id == "other" && SharedAlbumFolder.edition(of: shared.other) == "GB, 1992-11-12")
        #expect(shared.suggestedAlbum == "\(title) [2019]")
        #expect(throws: EncodingError.self) { try encoder.encode(disc, into: library) }
        #expect(!FileManager.default.fileExists(atPath: try encoder.plannedFiles(disc, into: library)[0].path))

        // With the year's name taken by a third edition, the date tells them apart.
        var renamed = disc
        renamed.release?.title = shared.suggestedAlbum
        let taken = try encoder.plannedFiles(renamed, into: library)[0].deletingLastPathComponent()
        try putOtherRelease(in: taken, id: "third")
        #expect(try encoder.sharedAlbumFolder(disc, into: library)?.suggestedAlbum == "\(title) [2019-09-27]")

        // Asked to, it goes in all the same.
        encoder.sharesAlbumFolder = true
        #expect(try encoder.encode(disc, into: library).count == 2)
    }

    /// *The Beatles* renamed "The Beatles [1987]": the first disc's update moves the album
    /// folder, with the second disc's files and report in it, and the second disc's update
    /// finds its report in the new folder.
    @Test func renamesASetWhoseFirstDiscMovesTheFolder() throws {
        let (folder2, library) = try makeRip()
        let root = folder2.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let (folder1, _) = try makeRip(disc1: true)
        defer { try? FileManager.default.removeItem(at: folder1.deletingLastPathComponent()) }
        let encoder = DiscEncoder(format: .flac)
        let files2 = try encoder.encode(try RippedDisc(folder: folder2), into: library)
        _ = try encoder.encode(try RippedDisc(folder: folder1), into: library)
        let album = files2[0].deletingLastPathComponent()
        let edits = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        try edits.remember(MetadataEdits(album: "Renamed Album"), forReleaseID: "rel")

        var moves = [(from: URL, to: URL)]()
        let first = try encoder.updateLibrary(
            reportAt: album.appending(path: "Rip Report (Disc 1).json"), library: library, editsStore: edits)
        let moved = try #require(first.movedFolder)
        #expect(moved.from.standardizedFileURL == album.standardizedFileURL)
        #expect(moved.to.lastPathComponent == "Renamed Album")
        moves.append(moved)
        let second = try encoder.updateLibrary(
            reportAt: LibraryUpdate.following(album.appending(path: "Rip Report (Disc 2).json"), moves: moves),
            library: library, editsStore: edits)
        #expect(second.files.count == 2 && second.movedFolder == nil)
        #expect(second.albumFolder?.lastPathComponent == "Renamed Album")
        #expect(try FLACTags.read(second.files[0]).contains { $0.key == "ALBUM" && $0.value == "Renamed Album" })
    }

    /// A kept rip whose album folder is gone (moved away by hand) is not taken for the album
    /// of the name it would have now, when that holds another edition's rip of the same TOC:
    /// those files are not this rip's to tag (review of ed745ec).
    @Test func leavesAnotherEditionsAlbumAloneWhenItsOwnIsGone() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let encoder = DiscEncoder(format: .flac)
        let source = folder.appending(path: "disc.json")
        let (files, record) = try encoder.encodeWithRecord(try RippedDisc(folder: folder), into: library)
        try #require(record).save(inReportAt: source)
        let oldAlbum = try #require(files.first).deletingLastPathComponent()
        try FileManager.default.moveItem(at: oldAlbum, to: root.appending(path: "archived-album"))
        // Another edition, the same TOC and track names, in the folder the new name gives.
        var other = try RippedDisc(folder: folder)
        other.release?.id = "other-edition"
        other.release?.title = "New Name"
        other.report?.release = other.release
        let otherDate = try #require(other.report).date.addingTimeInterval(3600)
        other.report?.date = otherDate
        let otherTrack = try #require(try encoder.encode(other, into: library).first)
        let otherReport = otherTrack.deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json")
        try RipReport.update(reportAt: otherReport) {
            $0.release = other.release
            $0.date = otherDate
        }
        let before = try Data(contentsOf: otherTrack)
        let edits = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        try edits.remember(MetadataEdits(album: "New Name"), forReleaseID: "rel")
        _ = try? encoder.updateLibrary(reportAt: source, library: library, editsStore: edits)
        #expect(try Data(contentsOf: otherTrack) == before)
        #expect(
            try FLACTags.read(otherTrack).contains { $0.key == "MUSICBRAINZ_ALBUMID" && $0.value == "other-edition" })
    }

    /// A rip encoded from the terminal, whose album's title MusicBrainz corrects: the album found
    /// by the old title is kept in the rip's report, so the library update finds it and renames it.
    @Test func keepsTheAlbumOfARefreshedReleaseFoundByTheOldName() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let encoder = DiscEncoder(format: .flac)
        let file = folder.appending(path: "disc.json")
        let files = try encoder.encode(try RippedDisc(folder: folder), into: library)
        #expect(try RipReport.read(from: file).encoding == nil)
        var fresh = try #require(try RipReport.read(from: file).release)
        fresh.title = "Corrected Album Title"
        let edits = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        try encoder.refreshRelease(reportAt: file, with: fresh, library: library, editsStore: edits)
        #expect(try RipReport.read(from: file).encoding != nil)
        let update = try encoder.updateLibrary(reportAt: file, library: library, editsStore: edits)
        #expect(update.files.count == files.count)
        #expect(update.albumFolder?.lastPathComponent == fresh.title)
    }

    /// A disc that leaves a custom set is a disc of its own again, and keeps the names it had in
    /// the set as its own edits: the set's album names, and its tracks'. Its release is the
    /// plain one Silverside makes, so Clear Edits can go back to it.
    @Test func keepsTheNamesOfADiscThatLeavesACustomSet() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let discJSON = folder.appending(path: "disc.json")
        let toc = try TOC(ctdbTOCString: try RipReport.read(from: discJSON).toc)
        let editsStore = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        let coverStore = ReleaseCoverStore(folder: root.appending(path: "covers"))
        let choiceStore = ReleaseChoiceStore(url: root.appending(path: "choices.json"))
        var set = CustomSet(title: "Seven Classic LPs", artist: "Dave Brubeck", discCount: 4)
        set.put(toc, at: 2, namedAs: .manual(toc: toc))
        _ = try DiscEncoder(format: .flac).changeRelease(
            reportAt: discJSON, to: set.release, library: library, editsStore: editsStore, coverStore: coverStore,
            choiceStore: choiceStore)
        try editsStore.remember(MetadataEdits(date: "1962"), forReleaseID: set.id)
        try MetadataEdits(tracks: [1: .init(title: "Typed Title")]).save(inReportAt: discJSON)

        let update = try DiscEncoder(format: .flac).leaveCustomSet(
            reportAt: discJSON, library: library, editsStore: editsStore, coverStore: coverStore,
            choiceStore: choiceStore)
        let release = try #require(try RipReport.read(from: discJSON).release)
        #expect(release.isManual && !release.isCustomSet && release.title == MusicBrainzRelease.manual(toc: toc).title)
        let edits = try #require(MetadataEdits.read(fromDiscJSONOf: folder))
        #expect(edits.album == "Seven Classic LPs" && edits.albumArtist == "Dave Brubeck" && edits.date == "1962")
        #expect(edits.tracks[1]?.title == "Typed Title")
        let named = edits.applied(to: release, toc: toc)
        #expect(named.title == "Seven Classic LPs" && named.medium(for: toc)?.tracks[0].title == "Typed Title")
        #expect(update.files.isEmpty || update.files[0].lastPathComponent.contains("Typed Title"))
    }

    /// No Release (Page McConnell's *Beauty of a Broken Heart*, which MusicBrainz lacks, matched
    /// Enrique Iglesias's *Be With You* by its track lengths): the rip becomes a disc of its own
    /// with every name it shows now and its cover, and loses the other release's IDs. The album
    /// edits and the cover it kept for that release go, but another rip's edits there stay, as
    /// does a cover chosen on a disc of that release, and the disc keeps the answer, so a lookup
    /// chooses no release.
    @Test func takesARipOffAReleaseThatOnlyNearlyFits() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let discJSON = folder.appending(path: "disc.json")
        let report = try RipReport.read(from: discJSON)
        let other = try #require(report.release)
        let toc = try TOC(ctdbTOCString: report.toc)
        let editsStore = ReleaseEditsStore(url: root.appending(path: "edits.json"))
        let coverStore = ReleaseCoverStore(folder: root.appending(path: "covers"))
        let choiceStore = ReleaseChoiceStore(url: root.appending(path: "choices.json"))
        let otherRip = RipIdentity(toc: "0:1:2", date: Date(timeIntervalSince1970: 0))
        try editsStore.remember(MetadataEdits(album: "Another Disc's"), forReleaseID: other.id, from: otherRip)
        try editsStore.remember(
            MetadataEdits(albumArtist: "Page McConnell", date: "2007", genre: "Jam"), forReleaseID: other.id,
            from: RipIdentity(report: report))
        try MetadataEdits(tracks: [1: .init(title: "Beauty of a Broken Heart")]).save(inReportAt: discJSON)
        let cover = CoverImage(data: try Data(contentsOf: folder.appending(path: "cover.jpg")))
        try choiceStore.remember(other, forDiscID: toc.musicBrainzDiscID)
        func noRelease() throws -> LibraryUpdate {
            try DiscEncoder(format: .flac).useNoRelease(
                reportAt: discJSON, library: library, editsStore: editsStore, coverStore: coverStore,
                choiceStore: choiceStore)
        }
        // A cover chosen on a real disc of the other release is that release's, even when this
        // rip has the same image: the rip got it from there.
        let snapshot = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        let saved = root.appending(path: "saved")
        try FileManager.default.createDirectory(at: saved, withIntermediateDirectories: true)
        for item in snapshot {
            try FileManager.default.copyItem(at: item, to: saved.appending(path: item.lastPathComponent))
        }
        try coverStore.remember(cover, forReleaseID: other.id, fromDisc: otherRip.toc)
        _ = try noRelease()
        #expect(coverStore.cover(forReleaseID: other.id) == cover)
        #expect(coverStore.coverSource(forReleaseID: other.id) == otherRip.toc)
        // Again from the start, with the cover chosen on this disc.
        for item in snapshot {
            try FileManager.default.removeItem(at: item)
            try FileManager.default.copyItem(at: saved.appending(path: item.lastPathComponent), to: item)
        }
        try coverStore.remember(cover, forReleaseID: other.id, fromDisc: report.toc)
        let shown = MetadataEdits.current(forReportAt: discJSON, release: other, store: editsStore)
            .applied(to: other, toc: toc)

        let update = try noRelease()
        let release = try #require(try RipReport.read(from: discJSON).release)
        #expect(release.isManual && release.barcode == nil && release.country == nil)
        let named = try #require(MetadataEdits.read(fromDiscJSONOf: folder)).applied(to: release, toc: toc)
        #expect(named.title == shown.title && named.artist == "Page McConnell" && named.date == "2007")
        // The user's own genre stays; the other release's would not.
        #expect(named.genre == "Jam")
        #expect(
            named.medium(for: toc)?.tracks.map(\.title) == ["Beauty of a Broken Heart", "Slipknot!"]
                && shown.medium(for: toc)?.tracks.map(\.title) == ["Beauty of a Broken Heart", "Slipknot!"])
        let tags = try FLACTags.read(try #require(update.files.first))
        #expect(!tags.contains { $0.key == "MUSICBRAINZ_ALBUMID" || $0.key == "BARCODE" })
        #expect(tags.contains { $0.key == "TITLE" && $0.value == "Beauty of a Broken Heart" })
        #expect(tags.contains { $0.key == "ALBUMARTIST" && $0.value == "Page McConnell" })
        #expect(editsStore.edits(forReleaseID: other.id, rip: nil) == MetadataEdits(album: "Another Disc's"))
        #expect(coverStore.cover(forReleaseID: other.id) == nil)
        #expect(coverStore.coverSource(forReleaseID: other.id) == nil)
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "cover.jpg").path))
        #expect(choiceStore.hasNoRelease(forDiscID: toc.musicBrainzDiscID))
        // Only a rip of a release from MusicBrainz can leave it.
        #expect(throws: EncodingError.self) {
            try DiscEncoder(format: .flac).useNoRelease(reportAt: discJSON, choiceStore: choiceStore)
        }
    }

    /// A library that moves, to a NAS for one: an album folder's report finds its album where
    /// the report is now, not where the encoding put it. A rip's disc.json keeps the album folder
    /// relative to the library, which the settings name, so it follows the library too.
    @Test func findsTheAlbumWhereTheLibraryIsNow() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let album = files[0].deletingLastPathComponent()
        let relative = String(album.standardizedFileURL.path.dropFirst(library.standardizedFileURL.path.count + 1))
        let moved = root.appending(path: "NAS/Silverside Library", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: moved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: library, to: moved)
        let report = moved.appending(path: relative).appending(path: "Rip Report (Disc 2).json")
        #expect(
            try RipReport.read(from: report).encoding?.folder
                == moved.appending(path: relative).standardizedFileURL.path)

        var encoding = try #require(try RipReport.read(from: report).encoding)
        encoding.folder = album.path
        let stored = encoding.stored(library: library)
        #expect(stored.folder == relative)
        #expect(encoding.stored(library: root.appending(path: "Elsewhere")).folder == album.path)
        var read = stored
        read.resolve(reportAt: folder.appending(path: "disc.json"), library: moved)
        #expect(read.folder == moved.appending(path: relative).standardizedFileURL.path)
        // An older report's whole path stays as it is.
        var older = encoding
        older.resolve(reportAt: folder.appending(path: "disc.json"), library: moved)
        #expect(older.folder == album.path)
    }

    /// Keep My Track Titles: each track keeps the title it has now, typed or the old release's;
    /// the album's names, the date, and the IDs are the new release's.
    @Test func keepsTheTrackTitlesOnAnotherRelease() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let discJSON = folder.appending(path: "disc.json")
        try MetadataEdits(album: "My Album", tracks: [1: .init(title: "Help on the Way (Live)")]).save(
            inReportAt: discJSON)
        let toc = try TOC(ctdbTOCString: try RipReport.read(from: discJSON).toc)
        var single = try #require(try RipReport.read(from: discJSON).release)
        single.id = "single"
        single.title = "Giants Stadium 1991"
        single.date = "1991"
        single.media = [single.media[1]]
        single.media[0].position = 1
        single.media[0].discIDs = [toc.musicBrainzDiscID]
        single.media[0].tracks[1].title = "Slipknot"
        _ = try DiscEncoder(format: .flac).changeRelease(
            reportAt: discJSON, to: single, keepingTrackTitles: true, library: library,
            editsStore: ReleaseEditsStore(url: root.appending(path: "edits.json")),
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")),
            choiceStore: ReleaseChoiceStore(url: root.appending(path: "choices.json")))
        let edits = try #require(MetadataEdits.read(fromDiscJSONOf: folder))
        #expect(edits.album == nil && edits.date == nil)
        #expect(edits.tracks == [1: .init(title: "Help on the Way (Live)"), 2: .init(title: "Slipknot!")])
        let named = edits.applied(to: try #require(try RipReport.read(from: discJSON).release), toc: toc)
        #expect(named.title == "Giants Stadium 1991" && named.date == "1991")
    }

    /// Look Up Metadata on an earlier rip: the release as MusicBrainz has it now, with the disc
    /// ID added since, goes into the rip's report and the album folder's; the rip's edits stay.
    @Test func refreshesTheReleaseInBothReports() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let discJSON = folder.appending(path: "disc.json")
        try MetadataEdits(tracks: [1: .init(title: "Typed")]).save(inReportAt: discJSON)
        let toc = try TOC(ctdbTOCString: try RipReport.read(from: discJSON).toc)
        var fresh = try #require(try RipReport.read(from: discJSON).release)
        #expect(fresh.lacksDiscID(of: toc))
        fresh.media[1].discIDs = [toc.musicBrainzDiscID]
        try DiscEncoder(format: .flac).refreshRelease(reportAt: discJSON, with: fresh, library: library)
        let album = files[0].deletingLastPathComponent().appending(path: "Rip Report (Disc 2).json")
        for report in [discJSON, album] {
            let release = try RipReport.read(from: report).release
            #expect(release?.lacksDiscID(of: toc) == false, "\(report.lastPathComponent)")
        }
        #expect(MetadataEdits.read(fromDiscJSONOf: folder)?.tracks[1]?.title == "Typed")
        var other = fresh
        other.id = "other"
        #expect(throws: EncodingError.self) {
            try DiscEncoder(format: .flac).refreshRelease(reportAt: discJSON, with: other)
        }
    }

    /// No disc of the release has the rip's TOC: nothing changes.
    @Test func refusesAReleaseWithoutTheDisc() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let discJSON = folder.appending(path: "disc.json")
        var other = try #require(try RipReport.read(from: discJSON).release)
        other.id = "other"
        other.media = [other.media[0]]
        let before = try Data(contentsOf: discJSON)
        #expect(throws: EncodingError.self) {
            try DiscEncoder(format: .flac).changeRelease(
                reportAt: discJSON, to: other, library: library,
                choiceStore: ReleaseChoiceStore(url: root.appending(path: "choices.json")))
        }
        #expect(try Data(contentsOf: discJSON) == before)
    }

    /// *Let It Be… Naked*: disc 1 tagged as the Japanese edition, disc 2 as the US one, in one
    /// album folder. Disc 1's report in the library changes to the US edition: it stays where it
    /// is, its CUE sheet is written again, and its album gain is now over both discs.
    @Test func changesOneDiscOfASetToTheOtherDiscsEdition() throws {
        let (folder2, library) = try makeRip()
        let root = folder2.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let (folder1, _) = try makeRip(disc1: true)
        defer { try? FileManager.default.removeItem(at: folder1.deletingLastPathComponent()) }
        try RipReport.update(reportAt: folder1.appending(path: "disc.json")) { $0.release?.id = "japan" }
        var encoder = DiscEncoder(format: .flac)
        let files2 = try encoder.encode(try RippedDisc(folder: folder2), into: library)
        // Asked about the other edition in the folder, the user put the disc there all the same.
        encoder.sharesAlbumFolder = true
        let files1 = try encoder.encode(try RippedDisc(folder: folder1), into: library)
        encoder.sharesAlbumFolder = false
        let album = files2[0].deletingLastPathComponent()
        #expect(files1[0].deletingLastPathComponent() == album)
        let report1 = album.appending(path: "Rip Report (Disc 1).json")
        #expect(try RipReport.read(from: report1).encoding?.replayGain?.release == nil)
        let release = try #require(try RipReport.read(from: folder2.appending(path: "disc.json")).release)

        let update = try encoder.changeRelease(
            reportAt: report1, to: release, library: library,
            editsStore: ReleaseEditsStore(url: root.appending(path: "edits.json")),
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")),
            choiceStore: ReleaseChoiceStore(url: root.appending(path: "choices.json")))
        #expect(update.report == report1 && update.albumFolder == album && update.renamed == 0)
        let saved = try RipReport.read(from: report1)
        #expect(saved.release?.id == "rel" && saved.encoding?.replayGain?.releaseDiscs == 2)
        let sheets = try FileManager.default.contentsOfDirectory(atPath: album.path).filter { $0.hasSuffix(".cue") }
        #expect(sheets.count == 2 && sheets.contains { $0.hasSuffix("(Disc 1).cue") })
        #expect(try FLACTags.read(files1[0]).contains { $0.key == "MUSICBRAINZ_ALBUMID" && $0.value == "rel" })
    }

    private func change(
        _ file: URL, to release: MusicBrainzRelease, root: URL, library: URL, cover: CoverImage? = nil
    ) throws -> LibraryUpdate {
        try DiscEncoder(format: .flac).changeRelease(
            reportAt: file, to: release, cover: cover, library: library,
            editsStore: ReleaseEditsStore(url: root.appending(path: "edits.json")),
            coverStore: ReleaseCoverStore(folder: root.appending(path: "covers")),
            choiceStore: ReleaseChoiceStore(url: root.appending(path: "choices.json")))
    }

    /// A Change Release that fails, here at a file of the same name in the new album folder,
    /// leaves the reports, the rip's edits, and the CUE sheet as they were (review of 9d515ed).
    @Test func putsBackAChangeOfReleaseThatFails() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = folder.appending(path: "disc.json")
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let album = files[0].deletingLastPathComponent()
        let albumReport = album.appending(path: "Rip Report (Disc 2).json")
        try MetadataEdits(album: "My Original Name").save(inReportAt: file)
        let (rip, albumBefore) = (try Data(contentsOf: file), try Data(contentsOf: albumReport))
        let sheets = CueSheet.sheets(in: album, namingOnly: Set(files.map(\.lastPathComponent)))
        #expect(!sheets.isEmpty)
        var release = try #require(try RipReport.read(from: file).release)
        release.id = "new-release"
        release.title = "Destination"
        let destination = library.appending(path: "Grateful Dead/Destination")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try Data("Not this rip's".utf8).write(to: destination.appending(path: files[0].lastPathComponent))
        #expect(throws: EncodingError.self) { try change(file, to: release, root: root, library: library) }
        #expect(try Data(contentsOf: file) == rip && Data(contentsOf: albumReport) == albumBefore)
        #expect(sheets.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }

    /// Disc 2 of two in one album folder changes to another edition, with a new cover: the
    /// new cover goes into disc 2's new folder, and disc 1 keeps its own (review of 9d515ed).
    @Test func leavesTheOtherDiscsCoverWhenOneDiscChanges() throws {
        let (folder2, library) = try makeRip()
        let (folder1, _) = try makeRip(disc1: true)
        let root = folder2.deletingLastPathComponent()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: folder1.deletingLastPathComponent())
        }
        let encoder = DiscEncoder(format: .flac)
        let files2 = try encoder.encode(try RippedDisc(folder: folder2), into: library)
        _ = try encoder.encode(try RippedDisc(folder: folder1), into: library)
        let album = files2[0].deletingLastPathComponent()
        let originalCover = try Data(contentsOf: album.appending(path: "cover.jpg"))
        let file = album.appending(path: "Rip Report (Disc 2).json")
        var release = try #require(try RipReport.read(from: file).release)
        release.id = "different-edition"
        release.title = "Different Edition"
        let newCover = try makeJPEG(width: 80, height: 80)
        let update = try change(file, to: release, root: root, library: library, cover: newCover)
        #expect(try RipReport.read(from: album.appending(path: "Rip Report (Disc 1).json")).release?.id == "rel")
        #expect(try Data(contentsOf: album.appending(path: "cover.jpg")) == originalCover)
        let moved = try #require(update.albumFolder)
        #expect(try Data(contentsOf: moved.appending(path: "cover.jpg")) == newCover.data)
    }

    /// A CUE sheet that names only files another report in the folder lists too is that rip's:
    /// Change Release leaves it (review of 9d515ed).
    @Test func keepsAnotherRipsCueSheetWhenTheReleaseChanges() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try DiscEncoder(format: .flac).encode(try RippedDisc(folder: folder), into: library)
        let album = files[0].deletingLastPathComponent()
        let file = album.appending(path: "Rip Report (Disc 2).json")
        var other = try RipReport.read(from: file)
        other.release?.id = "other-edition"
        other.encoding?.files = [.init(track: 1, file: files[0].lastPathComponent)]
        try other.write(to: album.appending(path: "Rip Report (Disc 1).json"))
        let cue = album.appending(path: "Other (Disc 1).cue")
        let cueData = Data("FILE \"\(files[0].lastPathComponent)\" WAVE\n".utf8)
        try cueData.write(to: cue)
        var release = try #require(try RipReport.read(from: file).release)
        release.id = "changed-edition"
        release.title = "Changed Edition"
        _ = try change(file, to: release, root: root, library: library)
        #expect(FileManager.default.fileExists(atPath: files[0].path))
        #expect((try? Data(contentsOf: cue)) == cueData)
    }

    /// An archive manifest has the release twice, its own and its report's: Change Release
    /// changes both, so that an encoding from the manifest takes the new one (review of 9d515ed).
    @Test func changesTheReleaseOfAManifestForItsEncoding() throws {
        let (folder, library) = try makeRip()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = folder.appending(path: "disc.json")
        let original = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        try JSONSerialization.data(withJSONObject: [
            "toc": original["toc"]!, "release": original["release"]!, "ripReport": original,
        ]).write(to: file)
        var release = try #require(try RipReport.read(from: file).release)
        release.id = "changed"
        release.title = "Changed"
        _ = try change(file, to: release, root: root, library: library)
        #expect(try RipReport.read(from: file).release?.id == "changed")
        #expect(try RippedDisc(folder: folder).release?.id == "changed")
    }
}
