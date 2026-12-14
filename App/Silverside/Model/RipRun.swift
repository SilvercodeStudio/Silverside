import Foundation
import Observation
import SilversideKit

/// One rip of a disc, as the engine reports it, for the track table, the progress bar, and the log.
@Observable
final class RipRun {
    enum Phase: Equatable {
        case starting
        case ripping
        case checkingCTDB
        case encoding
        case finished
        case stopped
        case failed(String)
    }

    /// Where a track is in its rip.
    enum TrackState: Equatable {
        case queued
        /// A read of the whole track: pass 1 is the first read, later passes compare, up to `passes`.
        case reading(pass: Int, passes: Int, fraction: Double)
        case rereading(round: Int, maximumRounds: Int, suspectSectors: Int)
        /// The test read of test and copy, after the rip's own reads.
        case testing(fraction: Double)
        /// The track's Q subchannel read in full for its index points, after the first read.
        case readingIndexes(fraction: Double)
        case finished(RipReport.Track)
        case skipped
    }

    /// Where a track is in the encoding after the rip.
    enum EncodeState: Equatable {
        case queued
        case encoding
        case encoded(URL)
        /// Not encoded: the files in the library were kept, or the rip stopped first.
        case notEncoded
        /// A track of digital silence that the encoding left out.
        case leftOut
        case failed
    }

    /// The library already has files of the disc: the rip waits for `answer(replaces:)`.
    struct OverwriteQuestion: Identifiable {
        let id = UUID()
        var existing: [URL]
        var album: String
        var folder: URL? { existing.first?.deletingLastPathComponent() }
    }

    /// The album's folder holds a rip of another release: the rip waits for `answerAlbumName(_:)`.
    struct AlbumNameQuestion: Identifiable {
        let id = UUID()
        var shared: SharedAlbumFolder
        var album: String
    }

    /// The rip found HDCD codes that change the audio: it waits for `answerHDCD(decodes:)`.
    struct HDCDQuestion: Identifiable {
        let id = UUID()
        var album: String
        /// What the codes ask for: "peak extend in every track; gain down to -3.0 dB in track 8".
        var features: String?
        var format: AudioFormat
        var recommendsDecoding: Bool { format.recommendsHDCDDecode }
    }

    /// The rip found a DTS stream: it waits for `answerDTS(_:)`.
    struct DTSQuestion: Identifiable {
        let id = UUID()
        var album: String
        /// What the stream is, from the report.
        var text: String?
        var format: AudioFormat
        /// True if ffmpeg is there to decode it.
        var canDecode: Bool
    }

    /// The rip found tracks of digital silence: it waits for `answerSilentTracks(leavesOut:)`.
    struct SilentTracksQuestion: Identifiable {
        let id = UUID()
        var album: String
        /// "Tracks 7-97 are digital silence (91 of 99 tracks, 1:31 in all)."
        var text: String
    }

    /// The rip found tracks with pre-emphasis: it waits for `answerPreEmphasis(deEmphasizes:)`.
    struct PreEmphasisQuestion: Identifiable {
        let id = UUID()
        var album: String
        /// "tracks 1-11, 28-29 (23 of 99)"
        var tracks: String
        var everyTrack: Bool
        var format: AudioFormat
    }

    /// The disc has data tracks: the rip waits for `answerDataTracks(saves:)` before it reads.
    struct DataTrackQuestion: Identifiable {
        let id = UUID()
        var album: String
        var tracks: [Int]
        /// The tracks' size, as the ISO images take it.
        var bytes: Int
        var isEnhanced: Bool
    }

    /// The disc has CD+G graphics: the rip waits for `answerVideo(_:)` before it reads.
    struct VideoQuestion: Identifiable {
        let id = UUID()
        var album: String
        var extended: Bool
    }

    /// The sectors of a track that the drive flagged, could not read, or that reads disagree on,
    /// counted from the track's start, for the error strip.
    struct TrackErrors: Equatable {
        var sectors: Int
        var flagged: Set<Int> = []
        var unreadable: Set<Int> = []
        var suspect: Set<Int> = []
        var unresolved: Set<Int> = []
        var isEmpty: Bool { flagged.isEmpty && unreadable.isEmpty && suspect.isEmpty && unresolved.isEmpty }
    }

    /// The audio before track 1, where a disc may hide a track.
    enum HiddenState: Equatable {
        case reading
        case kept(RipReport.HiddenTrack)
        /// The gap is silence: there is no track to keep.
        case silence
        /// Sectors could not be read, and the rest is silence: this drive may not read there.
        case unreadable(sectors: Int)
    }

    private(set) var phase = Phase.starting
    /// Why the rip stopped before it read, when the drive's read offset is not known.
    var offsetProblem: DiscRipError.OffsetProblem?
    var failedForOffset: Bool { offsetProblem != nil }
    /// Nil while the rip does not read the gap before track 1: there is none, or track 1 is not ripped.
    private(set) var hidden: HiddenState?
    private(set) var trackStates: [Int: TrackState] = [:]
    private(set) var trackErrors: [Int: TrackErrors] = [:]
    private(set) var summaries: [Int: String] = [:]
    /// The track being read, its position among the tracks to rip, and their count.
    private(set) var currentTrack: Int?
    private(set) var position = 0
    private(set) var count = 0
    private(set) var log: [String] = []
    /// What the CTDB check is doing now, from its log, while it runs.
    private(set) var ctdbStatus: String?
    /// True while the rip waits for the artwork download at the end.
    private(set) var isSavingArtwork = false
    /// The data track being saved as an ISO image, after the audio, and how much of it is read.
    private(set) var dataTrackProgress: (number: Int, fraction: Double)?
    /// True while the current track's CD+G graphics are read, before its audio.
    private(set) var readsGraphics = false
    /// The data tracks saved so far, by number, for the graph.
    private(set) var savedDataTracks: [Int: RipReport.DataTrack] = [:]
    /// Whether the rip saves the data tracks: from the options, or the answer; nil until asked.
    private(set) var savesDataTracks: Bool?
    private(set) var folder: URL?
    private(set) var readOffset: Int?
    private(set) var offsetSource: String?
    private(set) var accurateRipRecords: Int?
    private(set) var ctdbEntries: Int?
    private(set) var report: RipReport?
    private(set) var ctdb: RipReport.CTDBResult?
    private(set) var repairedTracks: [Int: Int] = [:]
    private(set) var result: DiscRipResult?
    private(set) var encodedFiles: [URL] = []
    /// Tracks encoded so far, for the progress bar while encoding.
    private(set) var encodedCount = 0
    private(set) var encodingFormat: AudioFormat?
    /// True if the rip encodes into the library when it ends.
    private(set) var encodes = false
    private(set) var encodeStates: [Int: EncodeState] = [:]
    /// The files that the library already had and the user kept, so the rip was not encoded.
    private(set) var keptFiles: [URL]?
    /// True when the rip was not encoded because AccurateRip and CTDB do not verify it: the rip
    /// itself is done, and the user can accept it as it is and encode it.
    private(set) var notEncodedUnverified = false
    /// What became of adding the files to Music: "Added 12 tracks to Music", or why not.
    private(set) var musicResult: String?
    /// True if the encoded files go into Music.
    private(set) var addsToMusic = false
    /// The questions that the rip waits for, each with the answer that Stop gives it: the one
    /// that changes nothing.
    private var pendingOverwrite = PendingQuestion<OverwriteQuestion, Bool>(unanswered: false)
    private var pendingAlbumName = PendingQuestion<AlbumNameQuestion, String?>(unanswered: nil)
    private var pendingHDCD = PendingQuestion<HDCDQuestion, Bool>(unanswered: false)
    private var pendingPreEmphasis = PendingQuestion<PreEmphasisQuestion, Bool>(unanswered: false)
    private var pendingSilentTracks = PendingQuestion<SilentTracksQuestion, Bool>(unanswered: false)
    private var pendingDTS = PendingQuestion<DTSQuestion, DTSChoice>(unanswered: .keep)
    private var pendingDataTracks = PendingQuestion<DataTrackQuestion, Bool>(unanswered: false)
    private var pendingVideo = PendingQuestion<VideoQuestion, CDGraphicsVideo.Request?>(unanswered: nil)
    var overwriteQuestion: OverwriteQuestion? { pendingOverwrite.question }
    var albumNameQuestion: AlbumNameQuestion? { pendingAlbumName.question }
    var hdcdQuestion: HDCDQuestion? { pendingHDCD.question }
    var preEmphasisQuestion: PreEmphasisQuestion? { pendingPreEmphasis.question }
    var silentTracksQuestion: SilentTracksQuestion? { pendingSilentTracks.question }
    var dtsQuestion: DTSQuestion? { pendingDTS.question }
    var dataTrackQuestion: DataTrackQuestion? { pendingDataTracks.question }
    var videoQuestion: VideoQuestion? { pendingVideo.question }
    /// How much of the video of the CD+G graphics is written, while it is; then the video.
    private(set) var videoProgress: Double?
    private(set) var videoFiles: [URL] = []
    private(set) var startDate = Date()
    private(set) var endDate: Date?
    /// Sectors read so far, over every track to rip, for the whole-rip progress.
    private(set) var sectorsDone = 0
    private(set) var sectorsInPass = 0
    private(set) var sectorsTotal = 0
    /// The drive's speed, from the current pass: sectors per second over 1× (75).
    private(set) var speed: Double?

    let disc: DiscInfo
    /// Hears each step of progress, for the Dock tile.
    @ObservationIgnored var onProgress: (@MainActor () -> Void)?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var passStart: (date: Date, sectors: Int)?
    @ObservationIgnored private var tracksToRip: [Int] = []
    @ObservationIgnored private var sectorsBefore: [Int: Int] = [:]
    /// Hears the question about files in the library, so the app can show the drive and ask for attention.
    @ObservationIgnored var onQuestion: (@MainActor () -> Void)?
    /// Hears the album's new name, when its folder held another release, so the drive shows it.
    @ObservationIgnored var onAlbumRenamed: (@MainActor (String) -> Void)?

    init(disc: DiscInfo) {
        self.disc = disc
    }

    var isRunning: Bool {
        switch phase {
        case .starting, .ripping, .checkingCTDB, .encoding: true
        case .finished, .stopped, .failed: false
        }
    }

    var elapsed: TimeInterval { (endDate ?? Date()).timeIntervalSince(startDate) }

    /// The fraction of the whole rip's sectors read in the first pass.
    var fraction: Double {
        guard sectorsTotal > 0 else { return 0 }
        return min(1, Double(sectorsDone + sectorsInPass) / Double(sectorsTotal))
    }

    /// The fraction of the tracks encoded, while encoding.
    var encodeFraction: Double {
        guard !tracksToRip.isEmpty else { return 0 }
        return min(1, Double(encodedCount) / Double(tracksToRip.count))
    }

    /// True while the current track is being read again, re-read, or test-read: time the
    /// estimate does not count.
    var isRereading: Bool {
        guard let currentTrack else { return false }
        switch trackStates[currentTrack] {
        case .reading(let pass, _, _): return pass > 1
        case .rereading, .testing, .readingIndexes: return true
        default: return false
        }
    }

    var secondsLeft: Int? {
        guard let speed, speed > 0, sectorsTotal > sectorsDone + sectorsInPass else { return nil }
        return Int(Double(sectorsTotal - sectorsDone - sectorsInPass) / (speed * Double(CDDA.sectorsPerSecond)))
    }

    /// Starts the rip on a thread of its own. The engine's events come back on the main queue, in order.
    func start(
        makeDrive: @escaping @Sendable () throws -> any CDDrive, identity: DriveIdentity, settings: Settings,
        options: DiscRipOptions, encodes: Bool, allowsUnverified: Bool = false, library: URL? = nil,
        onFinish: @escaping @MainActor () -> Void
    ) {
        self.encodes = encodes
        addsToMusic = encodes && options.addsToMusic
        tracksToRip = options.tracks ?? disc.toc.sessionAudioTracks.map(\.number)
        switch options.dataTracks {
        case _ where options.tracks != nil: savesDataTracks = false
        case .save: savesDataTracks = true
        case .skip: savesDataTracks = false
        case .ask: savesDataTracks = nil
        }
        // The rip reads the gap before track 1 first, when it rips track 1.
        if HiddenTrackRip.gapSectors(of: disc.toc) > 0, let first = disc.toc.audioTracks.first,
            tracksToRip.contains(first.number)
        {
            hidden = .reading
        }
        for track in disc.toc.audioTracks {
            trackStates[track.number] = tracksToRip.contains(track.number) ? .queued : .skipped
            trackErrors[track.number] = TrackErrors(sectors: disc.toc.sectorRange(of: track).count)
        }
        var before = 0
        for track in disc.toc.audioTracks where tracksToRip.contains(track.number) {
            sectorsBefore[track.number] = before
            before += disc.toc.sectorRange(of: track).count
        }
        sectorsTotal = before
        startDate = Date()
        add("Rip started.")
        let run = self
        task = Task.detached {
            do {
                let drive = try makeDrive()
                var rip = DiscRip(
                    drive: drive, identity: identity, settings: settings, options: options,
                    profiles: try DriveProfileStore())
                if encodes {
                    var encoder = DiscEncoder(settings: settings)
                    encoder.allowsUnverified = allowsUnverified
                    rip.encoder = encoder
                    if let library { rip.library = library }
                }
                rip.events = { event in
                    DispatchQueue.main.async { MainActor.assumeIsolated { run.handle(event) } }
                }
                rip.confirmOverwrite = { existing in await RipRun.answer { run.ask(existing, answer: $0) } }
                rip.chooseHDCD = { report, format in
                    await RipRun.answer { run.askHDCD(report, format: format, answer: $0) }
                }
                rip.chooseDataTracks = { tracks in await RipRun.answer { run.askDataTracks(tracks, answer: $0) } }
                rip.chooseVideo = { extended in await RipRun.answer { run.askVideo(extended: extended, answer: $0) } }
                rip.chooseDTS = { report, format, canDecode in
                    await RipRun.answer { run.askDTS(report, format: format, canDecode: canDecode, answer: $0) }
                }
                rip.chooseAlbumName = { shared in await RipRun.answer { run.askAlbumName(shared, answer: $0) } }
                rip.chooseSilentTracks = { report in await RipRun.answer { run.askSilentTracks(report, answer: $0) } }
                rip.choosePreEmphasis = { report, format in
                    await RipRun.answer { run.askPreEmphasis(report, format: format, answer: $0) }
                }
                let result = try await rip.run()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        run.result = result
                        run.end(.finished)
                        onFinish()
                    }
                }
            } catch is CancellationError {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        run.end(.stopped)
                        onFinish()
                    }
                }
            } catch EncodingError.notVerified {
                // Not a failure: the rip is done and kept, only not encoded.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        run.notEncodedUnverified = true
                        run.add("Not encoded: the rip is not verified. It is in the rips folder.")
                        run.end(.finished)
                        onFinish()
                    }
                }
            } catch {
                let message = RipRun.message(for: error)
                let offsetProblem: DiscRipError.OffsetProblem? =
                    if case DiscRipError.unknownOffset(_, let problem) = error { problem } else { nil }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        run.offsetProblem = offsetProblem
                        run.add("Failed: \(message)")
                        run.end(.failed(message))
                        onFinish()
                    }
                }
            }
        }
    }

    /// The engine's errors, worded for the app where they name the CLI.
    nonisolated static func message(for error: any Error) -> String {
        switch error {
        case DiscRipError.unknownOffset(let drive, let problem):
            return DiscRipError.unknownOffsetText(drive, problem)
                + " If you know the offset, set it in Settings › Drives."
        case EncodingError.notVerified(let track):
            return
                "Not encoded: track \(track) is not verified by AccurateRip or CTDB. The rip is in the rips folder."
        case EncodingError.exists(let file):
            return "Not encoded: \(file.path) is already in the library. The rip is in the rips folder."
        default:
            return "\(error)"
        }
    }

    /// The user accepted the rip as it is, and it goes to the library (`AppModel.acceptAndEncode`).
    func acceptedForEncoding() {
        notEncodedUnverified = false
        report?.accepted = Date()
        add("Accepted as-is; encoding it into the library.")
    }

    /// Stops after the read under way. The tracks ripped so far stay in the folder.
    func stop() {
        guard isRunning else { return }
        add("Stopping after the read under way…")
        task?.cancel()
        // A rip that waits for a question stops when it hears the answer: each question that
        // waits gets the answer that changes nothing.
        answer(replaces: pendingOverwrite.unanswered)
        answerAlbumName(pendingAlbumName.unanswered)
        answerHDCD(decodes: pendingHDCD.unanswered)
        answerPreEmphasis(deEmphasizes: pendingPreEmphasis.unanswered)
        answerSilentTracks(leavesOut: pendingSilentTracks.unanswered)
        answerDTS(pendingDTS.unanswered)
        answerDataTracks(saves: pendingDataTracks.unanswered)
        answerVideo(pendingVideo.unanswered)
        // A question that comes after this (the rip asked before it heard) gets that answer
        // too, and is not shown.
        pendingOverwrite.stopAsking()
        pendingAlbumName.stopAsking()
        pendingHDCD.stopAsking()
        pendingPreEmphasis.stopAsking()
        pendingSilentTracks.stopAsking()
        pendingDTS.stopAsking()
        pendingDataTracks.stopAsking()
        pendingVideo.stopAsking()
    }

    /// Asks a question on the main queue, in order with the rip's events, and waits for its
    /// answer: `ask` puts the question with the continuation it is given.
    nonisolated private static func answer<Answer: Sendable>(
        to ask: @escaping @MainActor @Sendable (CheckedContinuation<Answer, Never>) -> Void
    ) async -> Answer {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { MainActor.assumeIsolated { ask(continuation) } }
        }
    }

    /// After a question is put: the log says what the rip waits for, and the app shows the
    /// drive. Not for a question that came after Stop, which was not put (`shown` is false).
    private func asked(_ shown: Bool, _ line: String) {
        guard shown else { return }
        add(line)
        onQuestion?()
    }

    private func askDataTracks(_ tracks: [TOC.Track], answer: CheckedContinuation<Bool, Never>) {
        let toc = disc.toc
        let question = DataTrackQuestion(
            album: disc.title, tracks: tracks.map(\.number),
            bytes: tracks.reduce(0) { $0 + toc.sectorRange(of: $1).count * 2048 }, isEnhanced: toc.isEnhanced)
        let shown = pendingDataTracks.ask(question, answer)
        if !shown { savesDataTracks = false }
        asked(shown, "A data track. Waiting for an answer: save it, or rip the audio only…")
    }

    private func askVideo(extended: Bool, answer: CheckedContinuation<CDGraphicsVideo.Request?, Never>) {
        let shown = pendingVideo.ask(VideoQuestion(album: disc.title, extended: extended), answer)
        asked(shown, "CD+G graphics. Waiting for an answer: a video of them, or none…")
    }

    /// Answers the video question: the video's audio and pictures, or nil for no video.
    func answerVideo(_ request: CDGraphicsVideo.Request?) {
        guard pendingVideo.answer(request) else { return }
        add(
            request.map { "Making a video of the CD+G graphics after the rip, with \($0.audio.name) audio." }
                ?? "No video.")
    }

    /// Answers the data track question: true saves the data tracks.
    func answerDataTracks(saves: Bool) {
        guard pendingDataTracks.answer(saves) else { return }
        savesDataTracks = saves
        add(saves ? "Saving the data track after the audio." : "Ripping the audio only.")
    }

    private func askHDCD(_ report: RipReport, format: AudioFormat, answer: CheckedContinuation<Bool, Never>) {
        let shown = pendingHDCD.ask(
            HDCDQuestion(album: disc.title, features: HDCDStatus.features(of: report.tracks), format: format), answer)
        asked(
            shown, "HDCD codes that change the audio. Waiting for an answer: decode them, or keep the audio as pressed…"
        )
    }

    /// Answers the HDCD question: true decodes the codes.
    func answerHDCD(decodes: Bool) {
        guard pendingHDCD.answer(decodes) else { return }
        add(
            decodes
                ? "Decoding the HDCD codes." : "Keeping the audio as pressed, with its HDCD codes.")
    }

    private func askDTS(
        _ report: RipReport, format: AudioFormat, canDecode: Bool, answer: CheckedContinuation<DTSChoice, Never>
    ) {
        let shown = pendingDTS.ask(
            DTSQuestion(album: disc.title, text: report.dtsText, format: format, canDecode: canDecode), answer)
        asked(shown, "A DTS stream. Waiting for an answer: decode it, or keep the stream…")
    }

    /// Answers the DTS question.
    func answerDTS(_ choice: DTSChoice) {
        guard pendingDTS.answer(choice) else { return }
        switch choice {
        case .decode: add("Decoding the DTS stream into a copy beside the album.")
        case .decodeOnly: add("Decoding the DTS stream into the album.")
        case .keep, .ask: add("Keeping the DTS stream as the disc has it.")
        }
    }

    private func askSilentTracks(_ report: RipReport, answer: CheckedContinuation<Bool, Never>) {
        let shown = pendingSilentTracks.ask(
            SilentTracksQuestion(album: disc.title, text: report.silentTracksText ?? ""), answer)
        asked(shown, "Tracks of digital silence. Waiting for an answer: leave them out of the album, or keep them…")
    }

    /// Answers the silent tracks question: true leaves them out of the album.
    func answerSilentTracks(leavesOut: Bool) {
        guard pendingSilentTracks.answer(leavesOut) else { return }
        add(leavesOut ? "Leaving the silent tracks out of the album." : "Keeping the silent tracks.")
    }

    private func askPreEmphasis(_ report: RipReport, format: AudioFormat, answer: CheckedContinuation<Bool, Never>) {
        let question = PreEmphasisQuestion(
            album: disc.title, tracks: report.preEmphasisTracks ?? "",
            everyTrack: report.tracks.allSatisfy(\.preEmphasis), format: format)
        let shown = pendingPreEmphasis.ask(question, answer)
        asked(
            shown, "Tracks with pre-emphasis. Waiting for an answer: de-emphasize them, or keep the audio as pressed…")
    }

    /// Answers the pre-emphasis question: true takes the pre-emphasis out.
    func answerPreEmphasis(deEmphasizes: Bool) {
        guard pendingPreEmphasis.answer(deEmphasizes) else { return }
        add(deEmphasizes ? "De-emphasizing the tracks with pre-emphasis." : "Keeping the audio as pressed.")
    }

    private func askAlbumName(_ shared: SharedAlbumFolder, answer: CheckedContinuation<String?, Never>) {
        let shown = pendingAlbumName.ask(AlbumNameQuestion(shared: shared, album: disc.title), answer)
        asked(
            shown,
            "The album's folder holds another release (\(SharedAlbumFolder.edition(of: shared.other))). "
                + "Waiting for an answer…")
    }

    /// Answers the album name question: a name of the album's own, or nil for the same folder.
    func answerAlbumName(_ name: String?) {
        guard pendingAlbumName.answer(name) else { return }
        if name == nil { add("Putting the disc in the same folder as the other release.") }
    }

    private func ask(_ existing: [URL], answer: CheckedContinuation<Bool, Never>) {
        let shown = pendingOverwrite.ask(OverwriteQuestion(existing: existing, album: disc.title), answer)
        asked(
            shown,
            "The library already has \(Format.count(existing.count, "file")) of this disc. Waiting for an answer…")
    }

    /// Answers the question about files in the library: true replaces them, false keeps them and the rip.
    func answer(replaces: Bool) {
        guard pendingOverwrite.answer(replaces) else { return }
        add(replaces ? "Replacing the files in the library." : "Keeping the files in the library.")
    }

    private func end(_ phase: Phase) {
        let wasEncoding = self.phase == .encoding
        endDate = Date()
        self.phase = phase
        for (number, state) in encodeStates {
            switch state {
            case .encoding: encodeStates[number] = wasEncoding && phase != .stopped ? .failed : .notEncoded
            case .queued: encodeStates[number] = .notEncoded
            default: break
            }
        }
        currentTrack = nil
        if hidden == .reading { hidden = nil }
        for (number, state) in trackStates {
            if case .finished = state { continue }
            if state != .skipped { trackStates[number] = .queued }
        }
        switch phase {
        case .stopped: add("Stopped." + (folder.map { " The tracks ripped so far are in \($0.path)." } ?? ""))
        case .finished: add("Done. The rip took \(Format.duration(seconds: Int(elapsed))).")
        default: break
        }
    }

    /// Each line starts with the time, so the log says when each track, the check, and the
    /// encoding finished.
    private func add(_ line: String) {
        log.append(Self.clock.string(from: Date()) + "  " + line)
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    @ObservationIgnored private var ctdbStarted: Date?

    /// The text that the status bar shows.
    var statusText: String {
        if let videoProgress, phase == .ripping || phase == .encoding {
            return "Making the video of the CD+G graphics · \(Int(videoProgress * 100))%"
        }
        switch phase {
        case .starting: return "Starting…"
        case .ripping:
            if overwriteQuestion != nil || albumNameQuestion != nil {
                return "Waiting for your answer about the library…"
            }
            if hdcdQuestion != nil { return "Waiting for your answer about HDCD…" }
            if preEmphasisQuestion != nil { return "Waiting for your answer about pre-emphasis…" }
            if silentTracksQuestion != nil { return "Waiting for your answer about the silent tracks…" }
            if dtsQuestion != nil { return "Waiting for your answer about DTS…" }
            if dataTrackQuestion != nil { return "Waiting for your answer about the data track…" }
            if videoQuestion != nil { return "Waiting for your answer about a video…" }
            // The data track is read after the audio, while the last audio track is still current.
            if let (number, fraction) = dataTrackProgress {
                return "Saving data track \(number) · \(Int(fraction * 100))%"
            }
            // Between the last read and the encoding: the cover, the lookups' results, and the report.
            guard let currentTrack else {
                if isSavingArtwork { return "Saving the cover art…" }
                return fraction >= 1 ? "Finishing the rip…" : "Ripping…"
            }
            var text = "Ripping track \(currentTrack)" + (count > 1 ? " (\(position) of \(count))" : "")
            switch trackStates[currentTrack] {
            case .reading(let pass, let passes, _) where pass > 1: text += " · read \(pass) of up to \(passes)"
            case .rereading(let round, let maximum, let suspects):
                text += " · re-reading \(Format.count(suspects, "sector")), round \(round) of \(maximum)"
            case .testing: text += " · test read"
            case .readingIndexes: text += " · index points"
            default: if readsGraphics { text += " · CD+G graphics" }
            }
            return text
        case .checkingCTDB: return ctdbStatus ?? "Checking the disc against CUETools DB…"
        case .encoding:
            if !encodedFiles.isEmpty {
                return addsToMusic && musicResult == nil ? "Adding the files to Music…" : "Finishing…"
            }
            let format = encodingFormat?.rawValue.uppercased() ?? ""
            return "Encoding as \(format) · track \(min(encodedCount + 1, tracksToRip.count)) of \(tracksToRip.count)"
        case .finished:
            if notEncodedUnverified { return "Not encoded: the rip is not verified. It is in the rips folder." }
            if let report { return RipRun.headline(for: report) }
            return "Done"
        case .stopped: return "Stopped"
        case .failed(let message):
            // The banner above the tracks has the whole message.
            return failedForOffset ? "Failed: the drive's read offset is not known" : "Failed: \(message)"
        }
    }

    /// "All 6 tracks ripped accurately", or what is not right.
    static func headline(for report: RipReport) -> String {
        let total = report.tracks.count
        let verified = report.tracks.filter(report.proves).count
        if verified == total {
            return total == 1
                ? "The track ripped accurately" : RipSet.all(total, "tracks", capitalized: true) + " ripped accurately"
        }
        if verified == 0, report.tracks.allSatisfy({ $0.accurateRip == .notInDatabase }),
            report.ctdb.status != .notVerified
        {
            return Format.count(total, "track") + " ripped, but no database can check this disc"
        }
        return "\(verified) of \(total) tracks verified"
    }

    // MARK: Events

    private func handle(_ event: DiscRipEvent) {
        switch event {
        case .disc:
            phase = .ripping
        case .drive(let drive, let offset, let source):
            readOffset = offset
            offsetSource = source
            add(SilversideVersion.program)
            add(
                "Drive: \(drive.name) (firmware \(drive.revision)), read offset \(offset.signedDescription) (\(source))"
            )
        case .offsetFound(let found):
            add(found.summary)
        case .lookupFailed(let lookup, let error):
            add("\(lookup.rawValue): the lookup failed (\(error)). The rip goes on without it.")
        case .lookups(let records, let ctdb):
            accurateRipRecords = records
            ctdbEntries = ctdb?.entries
            add(
                "AccurateRip: "
                    + (records.map { $0 == 0 ? "disc not in the database" : "\($0) records" } ?? "not checked"))
            add(
                "CTDB: "
                    + (ctdb.map {
                        $0.entries == 0
                            ? "disc not in the database"
                            : "\($0.entries) entries, up to \($0.mostSubmissions) submissions"
                    } ?? "not checked"))
        case .customSet(let set, let position):
            add("Your set: \(set.artist) – \(set.title), disc \(position) of \(set.discCount)")
        case .release(let lookup):
            if let chosen = lookup?.chosen {
                add("MusicBrainz: " + chosen.summary(for: disc.toc))
                if let failure = lookup?.detailsFailure {
                    add(
                        "MusicBrainz: the release's own lookup failed (\(failure)), so the files get no writers or genre"
                    )
                }
            } else if let lookup {
                add(
                    lookup.ranked.isEmpty
                        ? "MusicBrainz: no release has this disc"
                        : "MusicBrainz: no release, as you chose: its releases only nearly fit this disc")
            }
        case .releaseLookupFailed(let error):
            add("MusicBrainz: the lookup failed (\(error))")
        case .folder(let folder, let insteadOf):
            self.folder = folder
            add("Folder: \(folder.path)" + (insteadOf.map { _ in " (another rip holds the usual folder)" } ?? ""))
        case .hiddenTrack(let hidden):
            self.hidden = .kept(hidden)
            add(
                "Hidden track before track 1: \(Format.duration(sectors: hidden.sectors)), "
                    + (hidden.readsAgree ? "\(hidden.reads) reads agree" : "NOT verified: \(hidden.reads) reads differ")
                    + ((hidden.unreadableSectors ?? []).isEmpty
                        ? "" : ", \(hidden.unreadableSectors!.count) sectors unreadable")
            )
        case .hiddenAreaUnreadable(let sectors, let total):
            hidden = .unreadable(sectors: sectors)
            add(
                "Before track 1: \(sectors) of \(total) sectors could not be read, and the rest is silence. "
                    + "This drive may not read before track 1; another drive may find a hidden track there.")
        case .poolFileSkipped(let file):
            add("Pool: \(file.url.lastPathComponent) was not used: \(file.reason).")
        case .trackStarted(let track, let position, let count):
            // The gap before track 1 is read first: a track's start with no hidden track means silence.
            if hidden == .reading { hidden = .silence }
            currentTrack = track.number
            self.position = position
            self.count = count
            sectorsDone = sectorsBefore[track.number] ?? sectorsDone
            sectorsInPass = 0
            trackStates[track.number] = .reading(pass: 1, passes: 1, fraction: 0)
            passStart = (Date(), 0)
        case .readingGraphics(_, let fraction):
            readsGraphics = fraction < 1
        case .graphicsFailed(let track, let message):
            readsGraphics = false
            add("Track \(track): the CD+G graphics were not saved: \(message)")
        case .reading(let event):
            readsGraphics = false
            handle(event)
        case .trackFinished(let track, let summary, let seconds):
            trackStates[track.number] = .finished(track)
            summaries[track.number] = summary
            trackErrors[track.number]?.suspect.formUnion(track.suspectSectors)
            trackErrors[track.number]?.unresolved.formUnion(track.unresolvedSectors)
            sectorsDone = (sectorsBefore[track.number] ?? 0) + track.sectors
            sectorsInPass = 0
            onProgress?()
            add(
                String(format: "Track %2d  %@  %d s  ", track.number, Format.duration(sectors: track.sectors), seconds)
                    + summary)
        case .controlBits(let summary):
            add("Control bits: " + summary)
        case .qSubchannelSampled(let cost, let every):
            add(TrackRipper.qSamplingSummary(readCost: cost, every: every))
        case .savingDataTrack(let number, let fraction):
            // After the audio's report, and the CTDB check.
            phase = .ripping
            currentTrack = nil
            if dataTrackProgress == nil { add("Data track \(number): saving it as an ISO image…") }
            dataTrackProgress = (number, fraction)
        case .dataTrackSaved(let track):
            dataTrackProgress = nil
            savedDataTracks[track.number] = track
            add(RipReport.dataTrackSummary(track))
        case .dataTrackFailed(let number, let message):
            dataTrackProgress = nil
            add("Data track \(number): not saved: \(message)")
        case .checkingCTDB:
            phase = .checkingCTDB
            currentTrack = nil
            ctdbStarted = Date()
            add("Checking the disc against CUETools DB…")
        case .repairLog(let line):
            add(line)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            ctdbStatus = "CUETools DB: " + trimmed.prefix(1).lowercased() + trimmed.dropFirst()
        case .repaired(let repair):
            ctdb = RipReport.CTDBResult(repair)
            ctdbStatus = nil
            if let ctdbStarted {
                add("CTDB: done in \(Format.duration(seconds: Int(Date().timeIntervalSince(ctdbStarted)))).")
            }
            phase = .ripping
        case .trackRepaired(let track):
            repairedTracks[track.number] = track.repairedSamples
            add(
                String(format: "  Track %2d  %d samples repaired", track.number, track.repairedSamples)
                    + track.accurateRipAfterRepair)
        case .ctdbNotChecked:
            add("CTDB: not checked, because it checks the whole disc, and some tracks were not ripped.")
        case .finished(let report, _, _):
            self.report = report
            ctdb = report.ctdb
            for track in report.tracks { trackStates[track.number] = .finished(track) }
            add(RipRun.headline(for: report))
        case .savingArtwork:
            isSavingArtwork = true
        case .artwork(let result):
            isSavingArtwork = false
            switch result {
            case .saved(let files, let other):
                add(
                    "Cover: saved \(files.count == 1 ? files[0].lastPathComponent : "\(files.count) images")"
                        + (other.map { ", from release \($0)" } ?? ""))
            default: add("Cover: \(result)")
            }
        case .artworkFailed(let error):
            isSavingArtwork = false
            add("Cover: the download failed (\(error))")
        case .encoding(let format):
            phase = .encoding
            encodingFormat = format
            encodedCount = 0
            for number in tracksToRip { encodeStates[number] = .queued }
            startNextEncode()
            onProgress?()
            add("Encoding as \(format.rawValue.uppercased())…")
        case .encodedTrack(let line):
            add("  \(line)")
        case .silentTracksLeftOut(let numbers):
            for number in numbers { encodeStates[number] = .leftOut }
            startNextEncode()
        case .trackEncoded(let number, let file):
            encodedCount += 1
            encodeStates[number] = .encoded(file)
            startNextEncode()
            onProgress?()
        case .albumRenamed(let name):
            onAlbumRenamed?(name)
            add("Album: “\(name)”, a name of its own.")
        case .encodingDeclined(let existing):
            keptFiles = existing
            for number in tracksToRip { encodeStates[number] = .notEncoded }
            add("Not encoded: the library keeps its files. The rip is in \(folder?.path ?? "the rips folder").")
        case .encoded(let files, let format, let record):
            encodedFiles = files
            report?.encoding = record
            let took = record?.seconds.map { " in \(Format.duration(seconds: $0))" } ?? ""
            add(
                "Encoded \(files.count) tracks as \(format.rawValue.uppercased())\(took), each checked against the rip."
            )
        case .ripDeleted:
            add("Deleted the rip's WAV files. The rip report is in the album folder.")
        case .ripKept(let folder):
            add("Kept the rip in \(folder.path): not every track is verified and encoded.")
        case .addedToMusic(let count):
            musicResult = "Added \(Format.count(count, "track")) to Music."
            add(musicResult!)
        case .addToMusicFailed(let error):
            musicResult = "Not added to Music: \(error)"
            add(musicResult!)
        case .writingVideo(let fraction):
            if videoProgress == nil { add("Making the video of the CD+G graphics…") }
            videoProgress = fraction
        case .videoWritten(let url):
            videoProgress = nil
            videoFiles.append(url)
            add("Video: \(url.path)")
        case .videoFailed(let message):
            videoProgress = nil
            add("The video was not made: \(message)")
        }
    }

    #if DEBUG
        /// The rip as an earlier rip's report has it, for a screenshot scene (`ScreenshotScene`):
        /// under way at `track`, `fraction` of the way through it, or finished with no `track`.
        /// No drive is read. The clock stays at `elapsed`, or for a finished rip, the time it took.
        func showScene(
            report: RipReport, folder: URL, track current: Int?, fraction: Double, elapsed: TimeInterval?,
            speed: Double?
        ) {
            encodes = report.encoding != nil
            tracksToRip = report.tracks.map(\.number)
            var before = 0
            for track in disc.toc.audioTracks {
                let sectors = disc.toc.sectorRange(of: track).count
                trackErrors[track.number] = TrackErrors(sectors: sectors)
                guard tracksToRip.contains(track.number) else {
                    trackStates[track.number] = .skipped
                    continue
                }
                trackStates[track.number] = .queued
                sectorsBefore[track.number] = before
                before += sectors
            }
            sectorsTotal = before
            readOffset = report.drive.readOffset
            offsetSource = report.drive.offsetSource
            self.folder = folder
            phase = .ripping
            for track in report.tracks.sorted(by: { $0.number < $1.number }) {
                if let current, track.number >= current { break }
                trackStates[track.number] = .finished(track)
                trackErrors[track.number]?.flagged = Set(track.c2Sectors ?? [])
                trackErrors[track.number]?.unreadable = Set(track.unreadableSectors ?? [])
                trackErrors[track.number]?.suspect = Set(track.suspectSectors)
                trackErrors[track.number]?.unresolved = Set(track.unresolvedSectors)
                sectorsDone = (sectorsBefore[track.number] ?? 0) + track.sectors
            }
            // An end date stops the clock; whether the rip runs follows its phase alone.
            let took =
                report.started.map { report.date.timeIntervalSince($0) + Double(report.encoding?.seconds ?? 0) }
            endDate = Date()
            startDate = endDate!.addingTimeInterval(-(elapsed ?? took ?? 0))
            if let current {
                currentTrack = current
                position = (tracksToRip.firstIndex(of: current) ?? 0) + 1
                count = tracksToRip.count
                sectorsDone = sectorsBefore[current] ?? 0
                sectorsInPass = Int(Double(trackErrors[current]?.sectors ?? 0) * fraction)
                trackStates[current] = .reading(pass: 1, passes: 1, fraction: fraction)
                self.speed = speed
                return
            }
            self.report = report
            ctdb = report.ctdb
            for track in report.tracks where track.repairedSamples > 0 {
                repairedTracks[track.number] = track.repairedSamples
            }
            if let encoding = report.encoding {
                encodingFormat = encoding.format
                encodedFiles = encoding.files.map { URL(filePath: encoding.folder).appending(path: $0.file) }
                for file in encoding.files {
                    encodeStates[file.track] = .encoded(URL(filePath: encoding.folder).appending(path: file.file))
                }
                encodedCount = encoding.files.count
            }
            sectorsDone = sectorsTotal
            phase = .finished
        }
    #endif

    /// The encoder writes the tracks in order, so the first one still queued is under way.
    private func startNextEncode() {
        if let next = tracksToRip.sorted().first(where: { encodeStates[$0] == .queued }) {
            encodeStates[next] = .encoding
        }
    }

    private func handle(_ event: RipEvent) {
        switch event {
        case .reading(let track, let pass, let passes, let progress):
            let fraction = progress.sectors > 0 ? Double(progress.sectorsRead) / Double(progress.sectors) : 0
            trackStates[track] = .reading(pass: pass, passes: passes, fraction: fraction)
            if pass == 1 {
                sectorsInPass = min(progress.sectorsRead, trackErrors[track]?.sectors ?? progress.sectorsRead)
            }
            trackErrors[track]?.flagged.formUnion(progress.flaggedInChunk)
            trackErrors[track]?.unreadable.formUnion(progress.unreadableInChunk)
            onProgress?()
            if let passStart {
                let seconds = Date().timeIntervalSince(passStart.date)
                if progress.chunk.lowerBound <= 0 || progress.sectorsRead < passStart.sectors {
                    self.passStart = (Date(), progress.sectorsRead)
                } else if seconds > 1.5 {
                    speed = Double(progress.sectorsRead - passStart.sectors) / seconds / Double(CDDA.sectorsPerSecond)
                }
            } else {
                passStart = (Date(), progress.sectorsRead)
            }
        case .rereading(let track, let round, let maximum, let suspects, _):
            trackStates[track] = .rereading(round: round, maximumRounds: maximum, suspectSectors: suspects.count)
            trackErrors[track]?.suspect.formUnion(suspects)
        case .testing(let track, let progress):
            let fraction = progress.sectors > 0 ? Double(progress.sectorsRead) / Double(progress.sectors) : 0
            trackStates[track] = .testing(fraction: fraction)
            onProgress?()
        case .readingIndexes(let track, let progress):
            let fraction = progress.sectors > 0 ? Double(progress.sectorsRead) / Double(progress.sectors) : 0
            trackStates[track] = .readingIndexes(fraction: fraction)
            onProgress?()
        }
    }
}
