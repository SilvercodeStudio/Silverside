import Foundation
import Observation
import SilversideKit

/// Work on earlier rips in the library, one disc after another: encoding the discs of a set
/// that are not in the library yet, and bringing encoded discs up to date with the set's
/// names and cover. The engine's lines become a log, and the outcome a headline.
@Observable
final class LibraryRun: Identifiable {
    enum Phase: Equatable {
        case running
        case finished
        case stopped
        case failed(String)
    }

    /// An HDCD decode of an earlier rip: as an album of its own beside the album, its title
    /// ending in `suffix` (" (HDCD)"), in `format`; or in place of the album's files, in their format.
    struct HDCDDecode {
        var rip: RecentRip
        var beside: Bool
        var format: AudioFormat
        var suffix = " (HDCD)"
    }

    /// A DTS decode of an earlier rip, with ffmpeg: as an album of its own beside the album,
    /// its title ending in `suffix` (" (5.1)"), in `format`; or in place of the album's files.
    struct DTSDecode {
        var rip: RecentRip
        var beside: Bool
        var format: AudioFormat
        var suffix = " (5.1)"
    }

    /// A change of an earlier rip's release.
    struct ReleaseChange {
        var rip: RecentRip
        var to: Target

        enum Target {
            /// Change Release: another release, with its cover if it has one. A custom set keeps
            /// the rip's names for its tracks (`keepsTrackNames`), and Keep My Track Titles keeps
            /// each track's title as it is now (`keepsTrackTitles`).
            case release(
                MusicBrainzRelease, cover: CoverImage?, keepsTrackNames: Bool = false, keepsTrackTitles: Bool = false)
            /// Take Out of Set: the rip becomes a disc of its own, with the names it had in its
            /// custom set (`DiscEncoder.leaveCustomSet`).
            case ownDisc
            /// No Release: the rip's release, `old`, only nearly fit its disc, and the rip becomes
            /// a disc of its own with the names it has now (`DiscEncoder.useNoRelease`).
            case noRelease(old: MusicBrainzRelease)
        }
    }

    /// What a run does.
    enum Work {
        /// Encodes rips into the library, and brings encoded ones up to date with their set's
        /// names and cover. `cover`, if given, becomes every disc's cover, as one chosen for the
        /// set; `discCovers` sets or removes a disc's own (a box set's sleeve), by its report file.
        case library(
            encode: [RecentRip], update: [RecentRip], cover: CoverImage? = nil, discCovers: [URL: DiscCoverChange] = [:]
        )
        case hdcd(HDCDDecode)
        case dts(DTSDecode)
        /// Add to Music: the rip whose album goes to Apple's Music app (`MusicAdd`).
        case music(RecentRip)
        /// A rip's release changes. The rips in `leaving` leave their custom set first: a disc
        /// that the rip takes the place of. The rips in `update`, the other discs of its
        /// releases, are brought up to date after the change, for their album gain.
        case release(ReleaseChange, leaving: [RecentRip] = [], update: [RecentRip])
        /// Rips leave their custom set, for a disc in a drive that takes their place there; the
        /// set's other discs, `update`, are brought up to date after.
        case leaveSet([RecentRip], update: [RecentRip])
    }

    let id = UUID()
    let title: String
    let work: Work
    /// The changed rip's report, where it is after the change (an album folder's report moves
    /// when its name or folder changes).
    private(set) var changedReport: (from: URL, to: URL)?
    private(set) var phase = Phase.running
    private(set) var log: [String] = []
    private(set) var encodedDiscs = 0
    private(set) var updatedDiscs = 0
    private(set) var decodedDiscs = 0
    private(set) var addedToMusic = 0
    private(set) var problems = 0
    private(set) var leftSet = 0
    /// The report files of the rips that left their set.
    private(set) var leftRips: Set<URL> = []
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let stopToken = StopToken()

    init(title: String, _ work: Work) {
        self.title = title
        self.work = work
    }

    var isRunning: Bool { phase == .running }

    var headline: String {
        switch phase {
        case .running:
            switch work {
            case .release, .leaveSet: return "Changing the release…"
            case .dts: return "Decoding DTS…"
            case .music: return "Adding to Music…"
            case .hdcd: return "Decoding HDCD…"
            case .library(let encode, _, _, _): return encode.isEmpty ? "Updating the library…" : "Encoding…"
            }
        case .stopped: return "Stopped after the disc under way."
        case .failed(let message): return "Failed: \(message)"
        case .finished:
            var parts = [String]()
            let updated = "\(Format.count(updatedDiscs, "disc")) brought up to date"
            switch work {
            case .library(let encode, let update, _, _):
                if !encode.isEmpty { parts.append("\(Format.count(encodedDiscs, "disc")) encoded") }
                if !update.isEmpty { parts.append(updated) }
            case .hdcd, .dts: parts.append("\(Format.count(decodedDiscs, "disc")) decoded")
            case .music: parts.append("\(Format.count(addedToMusic, "disc")) added to Music")
            case .release(_, _, let update), .leaveSet(_, let update):
                if changedReport != nil { parts.append("Release changed") }
                if leftSet > 0 { parts.append("\(Format.count(leftSet, "disc")) taken out of the set") }
                if !update.isEmpty { parts.append(updated) }
            }
            if problems > 0 { parts.append("\(Format.count(problems, "problem"))") }
            return parts.joined(separator: ", ") + "."
        }
    }

    /// Starts the work on a thread of its own.
    func start(settings: Settings, onFinish: @escaping @MainActor () -> Void) {
        let (run, work) = (self, self.work)
        let worker = Worker(run: self, settings: settings, stop: stopToken)
        task = Task.detached {
            let failure = worker.perform(work)
            worker.onMain {
                run.end(failure.map(Phase.failed) ?? (worker.stop.isStopped ? .stopped : .finished))
                onFinish()
            }
        }
    }

    /// Stops after the disc under way.
    func stop() {
        stopToken.stop()
        add("Stopping after the disc under way…")
    }

    private func end(_ phase: Phase) {
        self.phase = phase
        add(headline)
    }

    private func add(_ line: String) {
        log.append(line)
    }

    /// A run's work, on the thread that calls it. Each step tells the run on the main thread
    /// what it did.
    nonisolated private struct Worker: Sendable {
        let run: LibraryRun
        let settings: Settings
        let stop: StopToken

        var library: URL { settings.libraryURL }

        func onMain(_ body: @escaping @MainActor () -> Void) {
            DispatchQueue.main.async { MainActor.assumeIsolated(body) }
        }

        /// Does the work, and gives back why it failed, if it did.
        func perform(_ work: Work) -> String? {
            switch work {
            case .library(let toEncode, let update, let cover, let discCovers):
                bringUpToDate(update, encode: toEncode, cover: cover, discCovers: discCovers)
                encode(toEncode)
            // Stop can come before this thread starts: then nothing is decoded or added.
            case .hdcd(let decode): if !stop.isStopped { decodeHDCD(decode) }
            case .dts(let decode): if !stop.isStopped { decodeDTS(decode) }
            case .music(let rip): if !stop.isStopped { addToMusic(rip) }
            case .release(let change, let leaving, let update):
                // A disc that could not leave keeps its place, so the disc that was to take it does not.
                if let first = leave(leaving).first {
                    let message =
                        "\(change.rip.title): not changed, as \(first.title) is still in its place in the set."
                    onMain { run.add(message) }
                    return message
                }
                if let failure = changeRelease(change) { return failure }
                // The other discs are brought up to date only after the change, for their album gain.
                bringUpToDate(update)
            case .leaveSet(let rips, let update):
                _ = leave(rips)
                bringUpToDate(update)
            }
            return nil
        }

        /// Takes rips out of their custom set, and gives back the ones that stayed. A disc
        /// whose place in a set another takes leaves first, so that its files make way.
        private func leave(_ leaving: [RecentRip]) -> [RecentRip] {
            var stayed = [RecentRip]()
            for rip in leaving {
                do {
                    var encoder = DiscEncoder(settings: settings)
                    encoder.log = { line in onMain { run.add("  \(line)") } }
                    _ = try encoder.leaveCustomSet(reportAt: rip.file, library: library)
                    onMain {
                        run.leftSet += 1
                        run.leftRips.insert(rip.file)
                        run.add("\(rip.title): taken out of the set, a disc of its own with the names it had there.")
                    }
                } catch {
                    stayed.append(rip)
                    onMain {
                        run.problems += 1
                        run.add("\(rip.title): not taken out of the set: \(error)")
                    }
                }
            }
            return stayed
        }

        /// Changes a rip's release, and gives back why it failed, if it did.
        private func changeRelease(_ change: ReleaseChange) -> String? {
            let rip = change.rip
            do {
                var encoder = DiscEncoder(settings: settings)
                encoder.log = { line in onMain { run.add("  \(line)") } }
                let result: LibraryUpdate
                let outcome: String
                switch change.to {
                case .release(let release, let cover, let keepsTrackNames, let keepsTrackTitles):
                    result = try encoder.changeRelease(
                        reportAt: rip.file, to: release, keepingTrackEdits: keepsTrackNames,
                        keepingTrackTitles: keepsTrackTitles, cover: cover, library: library)
                    outcome = "now \(release.artist) – \(release.title)"
                case .ownDisc:
                    result = try encoder.leaveCustomSet(reportAt: rip.file, library: library)
                    outcome = "taken out of the set"
                case .noRelease(let old):
                    result = try encoder.useNoRelease(reportAt: rip.file, library: library)
                    outcome = "no longer \(old.artist) – \(old.title)"
                }
                onMain {
                    run.changedReport = (rip.file, result.report)
                    run.add(
                        "\(rip.title): \(outcome)"
                            + (result.albumFolder == nil
                                ? "; not encoded yet, so the files get the names when it is."
                                : "; wrote the tags of \(Format.count(result.files.count, "file"))"
                                    + (result.renamed > 0 ? ", renamed \(result.renamed)." : ".")))
                }
                return nil
            } catch {
                onMain {
                    run.problems += 1
                    run.add("\(rip.title): the release was not changed: \(error)")
                }
                return "\(error)"
            }
        }

        /// Every disc takes the set's current names and the cover, a rip in `encode` before it is
        /// encoded: an encoded disc has its files written again, and a rip that is not encoded
        /// yet keeps them in its disc.json. A disc that renames the album folder moves the other
        /// discs' files and reports in it too. Only the rips in `update` are counted.
        private func bringUpToDate(
            _ update: [RecentRip], encode: [RecentRip] = [], cover: CoverImage? = nil,
            discCovers: [URL: DiscCoverChange] = [:]
        ) {
            var moves = [(from: URL, to: URL)]()
            for rip in update + encode where !stop.isStopped {
                do {
                    var encoder = DiscEncoder(settings: settings)
                    encoder.log = { line in onMain { run.add("  \(line)") } }
                    let result = try encoder.updateLibrary(
                        reportAt: LibraryUpdate.following(rip.file, moves: moves), cover: cover, forWholeSet: true,
                        discCover: discCovers[rip.file] ?? .keep, library: library)
                    if let moved = result.movedFolder { moves.append(moved) }
                    if update.contains(where: { $0.file == rip.file }) {
                        onMain {
                            run.updatedDiscs += 1
                            run.add(
                                "\(rip.title): wrote the tags of \(Format.count(result.files.count, "file"))"
                                    + (result.renamed > 0 ? ", renamed \(result.renamed)" : "") + ".")
                        }
                    }
                } catch {
                    onMain {
                        run.problems += 1
                        run.add("\(rip.title): \(error)")
                    }
                }
            }
        }

        private func encode(_ encode: [RecentRip]) {
            for rip in encode where !stop.isStopped {
                do {
                    let disc = try RippedDisc(folder: rip.folder)
                    var encoder = DiscEncoder(settings: settings)
                    encoder.log = { line in onMain { run.add("  \(line)") } }
                    onMain { run.add("\(rip.title): encoding as \(settings.format.rawValue.uppercased())…") }
                    // A DTS-CD as the setting says; asking is for a rip, so here the stream is kept.
                    let encoded = try encoder.encodeWithRecord(
                        disc, into: library, dts: settings.dts == .ask ? .keep : settings.dts)
                    let (files, record) = (encoded.files, encoded.encoding)
                    try record?.save(inReportAt: rip.folder.appending(path: "disc.json"))
                    // Music plays a DTS stream as static, so it gets the decode, if there is one; FLAC
                    // goes in as copies, and an album that Music has already is left out.
                    let (musicFiles, musicFormat) = encoded.musicFiles
                    if settings.addToMusic, let musicFormat, let album = musicFiles.first?.deletingLastPathComponent() {
                        var music = MusicAdd(settings: settings)
                        music.log = { line in onMain { run.add("  \(line)") } }
                        do {
                            let added = try music.addUnlessThere(musicFiles, format: musicFormat, album: album)
                            // The album's own report keeps the add; a decoded copy beside it is another album.
                            if !encoded.holdsStream {
                                try? RipReport.Encoding.saveMusic(
                                    added.record, reportAt: rip.folder.appending(path: "disc.json"))
                            }
                            onMain { run.add("\(rip.title): added \(Format.count(added.tracks, "track")) to Music.") }
                        } catch {
                            onMain { run.add("\(rip.title): not added to Music: \(error)") }
                        }
                    }
                    let deletes =
                        !settings.keepRipAfterEncoding
                        && files.count + (record?.silentTracksLeftOut?.count ?? 0) == disc.tracks.count
                        && disc.isFinished
                    let deleted =
                        try deletes && disc.deleteRipFiles(albumFolder: record.map { URL(filePath: $0.folder) })
                    onMain {
                        run.encodedDiscs += 1
                        run.add(
                            "\(rip.title): encoded \(Format.count(files.count, "track"))"
                                + (deleted ? "; the rip's WAV files were deleted." : "."))
                    }
                } catch EncodingError.exists(let file) {
                    onMain {
                        run.problems += 1
                        run.add(
                            "\(rip.title): the library already has \(file.lastPathComponent). Use Update the Library.")
                    }
                } catch EncodingError.sharedAlbumFolder(let folder, let other, let suggested, _) {
                    onMain {
                        run.problems += 1
                        run.add(
                            "\(rip.title): \(folder.lastPathComponent) holds a rip of another release of the album "
                                + "(\(other)). Give this one a name of its own, such as “\(suggested)”, and encode again."
                        )
                    }
                } catch {
                    onMain {
                        run.problems += 1
                        run.add("\(rip.title): \(error)")
                    }
                }
            }
        }

        private func decodeHDCD(_ hdcd: HDCDDecode) {
            let rip = hdcd.rip
            do {
                // The rip's WAV files when it still has them, else the album's lossless files.
                let disc =
                    rip.hasAudio ? try RippedDisc(folder: rip.folder) : try RippedDisc(albumReportAt: rip.file)
                let format = hdcd.beside ? hdcd.format : rip.report.encoding?.format ?? hdcd.format
                var encoder = DiscEncoder(settings: settings, format: format)
                encoder.decodesHDCD = true
                if hdcd.beside {
                    encoder.albumSuffix = hdcd.suffix
                } else {
                    // In place: the album is where it is, beside whatever else the folder holds.
                    encoder.overwrites = true
                    encoder.sharesAlbumFolder = true
                }
                encoder.log = { line in onMain { run.add("  \(line)") } }
                onMain {
                    run.add(
                        "\(rip.title): decoding HDCD as \(format.rawValue.uppercased()), "
                            + (hdcd.beside ? "beside the album…" : "in place of the album's files…"))
                }
                let (files, record) = try encoder.encodeWithRecord(disc, into: library)
                // In place, the rip's own report follows its files; a copy beside it is not the rip's.
                if !hdcd.beside, rip.hasAudio { try record?.save(inReportAt: rip.file) }
                onMain {
                    run.decodedDiscs += 1
                    run.add(
                        "\(rip.title): wrote \(Format.count(files.count, "file")), tagged HDCD=decoded"
                            + (files.first.map {
                                ", in \(($0.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)"
                            } ?? "")
                            + ".")
                }
            } catch {
                onMain {
                    run.problems += 1
                    run.add("\(rip.title): \(error)")
                }
            }
        }

        private func decodeDTS(_ dts: DTSDecode) {
            let rip = dts.rip
            do {
                // The rip's WAV files when it still has them, else the album's lossless files.
                let disc =
                    rip.hasAudio ? try RippedDisc(folder: rip.folder) : try RippedDisc(albumReportAt: rip.file)
                let format = dts.beside ? dts.format : rip.report.encoding?.format ?? dts.format
                var encoder = DiscEncoder(settings: settings, format: format)
                encoder.decodesDTS = true
                if dts.beside { encoder.albumSuffix = dts.suffix }
                encoder.log = { line in onMain { run.add("  \(line)") } }
                onMain {
                    run.add(
                        "\(rip.title): decoding DTS as \(format.rawValue.uppercased()), "
                            + (dts.beside ? "beside the album…" : "in place of the album's files…"))
                }
                // In place, the album loses its " (DTS 5.1)", beside whatever else the folder holds.
                let (files, record) =
                    try dts.beside
                    ? encoder.encodeWithRecord(disc, into: library) : encoder.decodeDTSInPlace(disc, into: library)
                // In place, the rip's own report follows its files; a copy beside it is not the rip's.
                if !dts.beside, rip.hasAudio { try record?.save(inReportAt: rip.file) }
                onMain {
                    run.decodedDiscs += 1
                    run.add(
                        "\(rip.title): wrote \(Format.count(files.count, "file")) in \(record?.dtsDecoded ?? "surround"),"
                            + " tagged DTS=decoded"
                            + (files.first.map {
                                ", in \(($0.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)"
                            } ?? "")
                            + ".")
                }
            } catch {
                onMain {
                    run.problems += 1
                    run.add("\(rip.title): \(error)")
                }
            }
        }

        private func addToMusic(_ rip: RecentRip) {
            do {
                let (files, format) = try MusicAdd.files(of: rip.report)
                var adder = MusicAdd(settings: settings)
                adder.log = { line in onMain { run.add("  \(line)") } }
                onMain { run.add("\(rip.title): adding to Music…") }
                let added = try adder.add(files, format: format, album: files[0].deletingLastPathComponent())
                try? RipReport.Encoding.saveMusic(added.record, reportAt: rip.file)
                onMain {
                    run.addedToMusic += 1
                    run.add("\(rip.title): added \(Format.count(added.tracks, "track")) to Music.")
                }
            } catch {
                onMain {
                    run.problems += 1
                    run.add("\(rip.title): not added to Music: \(error)")
                }
            }
        }
    }
}
