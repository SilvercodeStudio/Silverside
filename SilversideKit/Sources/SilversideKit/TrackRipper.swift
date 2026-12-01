/// How one ripped track compares with the AccurateRip database.
public enum AccurateRipVerification: Equatable, Sendable {
    /// The track matches. Each confidence is the number of submissions for that
    /// checksum version, or 0 if that version does not match.
    case accurate(v1Confidence: Int, v2Confidence: Int)
    /// The database has the disc, but no checksum for this track matches.
    case notAccurate
    /// The database does not have the disc, or it was not checked.
    case notChecked

    /// True for a match that holds up where many candidates were tested (the secure ripper's
    /// search of sector versions), or the audio came from such a test (an earlier rip's
    /// file): both checksums match, or the checksum is one of the track's best-supported.
    /// One of thousands of wrong combinations can match a 32-bit checksum by chance, most
    /// likely one of the many that few rips have.
    public func isProof(among known: [AccurateRipRecord.Track]) -> Bool {
        guard case .accurate(let v1, let v2) = self else { return false }
        return (v1 > 0 && v2 > 0) || max(v1, v2) >= (known.map(\.confidence).max() ?? 0)
    }
}

/// One ripped track.
public struct TrackRip: Sendable {
    public var track: TOC.Track
    public var samples: [UInt32]
    public var checksum: AccurateRipChecksum
    public var verification: AccurateRipVerification
    /// The drive offsets at which this track matches AccurateRip. There can be
    /// more than one, because pressings of a disc are shifted against each other.
    public var matchingOffsets: [Int]
    /// The samples, by index in the track, that the drive flagged with C2 errors. Nil
    /// if the rip did not read C2 flags.
    public var c2Samples: [Int]?
    /// The samples, by index in the track, from sectors that could not be read. They are silence.
    public var unreadableSamples: [Int] = []
    /// The control bits of the track's Q frames in the read. Nil if the drive did not read them.
    public var subchannel: SubchannelControl?
    /// The positions in the valid ADR 1 frames of the read, the track's and the next pregap's,
    /// for its index points (`PregapFinder.indexes`). Empty if the drive did not read Q frames.
    public var qPositions: [QSubchannel.Position] = []
    /// True if the read took Q from some chunks only, found an index after 01 there, and so
    /// read the track's whole Q subchannel again (`TrackRipper.qEvery`).
    public var qReadInFull = false
}

/// Rips tracks with offset correction and checks them against AccurateRip.
public struct TrackRipper {
    public let reader: AudioReader
    /// The disc's AccurateRip records. Empty if the disc is not in the database or the rip is offline.
    public let records: [AccurateRipRecord]
    /// If true, the first read of each track asks for C2 error flags. A drive that
    /// refuses gives a plain read.
    public var readsC2 = false
    /// If true, the first read of each track reads its Q subchannel too, for the control bits
    /// (pre-emphasis, copy permitted, four-channel). A drive that refuses gives a read without it.
    public var readsQ = true

    /// The first read takes Q from every `qEvery`-th chunk: 1 for every chunk. Some drives read
    /// at half speed with Q (`DriveProfile.qReadCost`), so they take it from some chunks only:
    /// enough frames for the control bits, and for any index that lasts longer than
    /// `qEvery + 1` chunks. A track where those frames show an index after 01 then has its whole
    /// Q subchannel read, so that a shorter index next to it is not missed. With 0, the first
    /// read takes no Q, and the track's Q comes from short reads of its own before the audio
    /// (`qSampleWindows`).
    public var qEvery = 1

    /// The sectors of each read of Q that a track gets when its first read takes none (`qEvery`
    /// 0): 1 second. The PX-708A gave 11 valid frames in 100, so about 8.
    static let qSampleSectors = 75

    /// The valid frames of the track itself that those reads must find, for its control bits,
    /// before they stop.
    static let qSampleFrames = 5

    /// Where those reads go, in order, until they find `qSampleFrames`: the last second of
    /// `sectors` first, since an index after 01 lasts to the track's end and so shows there
    /// wherever it starts; then a second ending 2, 4, 8, and 16 seconds before the end, past
    /// damage; last the middle. A track shorter than these reads gets one read of it all.
    /// `sampleQ` starts them again before the next track's pregap, when it finds one.
    static func qSampleWindows(of sectors: Range<Int>) -> [Range<Int>] {
        let count = min(qSampleSectors, sectors.count)
        let ends = [0, 150, 300, 600, 1200].map { sectors.upperBound - $0 }.filter { $0 - count >= sectors.lowerBound }
        let middle = sectors.lowerBound + (sectors.count - count) / 2
        var windows = [Range<Int>]()
        for window in ends.map({ ($0 - count)..<$0 }) + [middle..<(middle + count)] where !windows.contains(window) {
            windows.append(window)
        }
        return windows
    }

    /// `qEvery` for a drive whose reads with Q take this many times as long as without, or
    /// 1 if they cost little more (MATSHITA and ASUS: no more; GUC0N and PLDS DS8A5SH: 2.2).
    /// A drive that slows down far more takes no Q in the first read at all (0): the Plextor
    /// PX-708A read 48 times as long with Q, so a chunk with Q in 6 slowed every read to 0.3×,
    /// the drive speeding up and slowing down again for each (GitHub issue 6).
    public static func qEvery(forReadCost cost: Double?) -> Int {
        guard let cost, cost >= 1.6 else { return 1 }
        return cost >= 4 ? 0 : 6
    }

    /// Samples read before and after each track, so other offsets can be checked.
    /// AccurateRip skips this many samples at the disc's edges.
    static let margin = 5 * CDDA.samplesPerSector

    /// If the sector 450 checksum matches at more offsets than this, the sector is
    /// probably silent, and the matches say nothing.
    static let maximumFrame450Matches = 16

    public init(reader: AudioReader, records: [AccurateRipRecord]) {
        self.reader = reader
        self.records = records
    }

    /// Whether a track is the disc's first or last audio track, where AccurateRip skips samples.
    func edges(of track: TOC.Track) -> (isFirst: Bool, isLast: Bool) {
        let audio = reader.toc.audioTracks
        guard let index = audio.firstIndex(of: track) else { preconditionFailure("Not an audio track of this disc") }
        return (index == 0, index == audio.count - 1)
    }

    /// A track's Q frames from short reads (`qSampleWindows`), for a first read that takes
    /// none. A track's range ends with the next track's pregap, whose frames name the next
    /// track: where the reads find such frames, the pregap's start is found (`PregapFinder`),
    /// and the reads start again from there, so that an index that ends at the pregap shows.
    /// A pregap of 10 seconds after an index of 3 put every fixed read in the pregap or
    /// before the index.
    func sampleQ(of track: TOC.Track, in sectors: Range<Int>) throws -> [QSubchannel] {
        let toc = reader.toc
        let next = toc.tracks.firstIndex(of: track).flatMap { $0 + 1 < toc.tracks.count ? toc.tracks[$0 + 1] : nil }
        var windows = Self.qSampleWindows(of: sectors)
        var read = Set<Range<Int>>()
        var frames = [QSubchannel]()
        var foundPregap = false
        while let window = windows.first {
            windows.removeFirst()
            guard read.insert(window).inserted else { continue }
            let got = try reader.readQ(window)
            frames += got
            if frames.filter({ $0.position?.track == track.number }).count >= Self.qSampleFrames { break }
            if !foundPregap, let next, got.contains(where: { $0.position?.track == next.number }) {
                foundPregap = true
                if let pregap = try? PregapFinder.pregap(of: next, in: toc, drive: reader.drive),
                    next.startLBA - pregap > sectors.lowerBound
                {
                    windows = Self.qSampleWindows(of: sectors.lowerBound..<(next.startLBA - pregap))
                }
            }
        }
        return frames
    }

    /// The AccurateRip records' entries for one track.
    func known(for track: TOC.Track) -> [AccurateRipRecord.Track] {
        guard let index = reader.toc.audioTracks.firstIndex(of: track) else { return [] }
        return records.entries(forTrackAt: index)
    }

    /// How a track's checksum compares with the AccurateRip records' entries for the track.
    public static func verification(
        of checksum: AccurateRipChecksum, known: [AccurateRipRecord.Track]
    ) -> AccurateRipVerification {
        guard !known.isEmpty else { return .notChecked }
        let v1 = known.filter { $0.checksum == checksum.v1 }.reduce(0) { $0 + $1.confidence }
        let v2 = known.filter { $0.checksum == checksum.v2 }.reduce(0) { $0 + $1.confidence }
        return v1 + v2 > 0 ? .accurate(v1Confidence: v1, v2Confidence: v2) : .notAccurate
    }

    /// Rips a track. `progress` hears about the read as it goes; `passes` is how many reads
    /// of the track there can be in all, for the event.
    public func rip(_ track: TOC.Track, passes: Int = 1, progress: ((RipEvent) -> Void)? = nil) throws -> TrackRip {
        let toc = reader.toc
        let (isFirst, isLast) = edges(of: track)
        let sectors = toc.sectorRange(of: track)
        let start = sectors.lowerBound * CDDA.samplesPerSector
        let length = sectors.count * CDDA.samplesPerSector
        let margin = Self.margin

        let positions = (start - margin)..<(start + length + margin)
        var read: AudioReader.Read
        var flagged: [Int]?
        // On a drive where Q is costly, short reads of the track's own Q, before its audio.
        let sampled = readsQ && qEvery == 0 ? try sampleQ(of: track, in: sectors) : []
        let firstReadQ = readsQ && qEvery > 0
        let readOffset = reader.readOffset
        let report = progress.map { progress in
            { (read: ReadProgress) in
                progress(
                    .reading(
                        track: track.number, pass: 1, passes: passes,
                        progress: read.inTrack(startingAt: start, readOffset: readOffset))
                )
            }
        }
        if readsC2,
            let withC2 = try? reader.read(
                positions, withC2: true, withQ: firstReadQ, qEvery: qEvery, progress: report)
        {
            // Flags that the drive gave count even if some chunks came without them.
            (read, flagged) = (withC2, withC2.c2Available || !withC2.flagged.isEmpty ? withC2.flagged : nil)
        } else {
            read = try reader.read(positions, withC2: false, withQ: firstReadQ, qEvery: qEvery, progress: report)
        }
        var frames = read.q + sampled
        var qReadInFull = false
        if readsQ && qEvery != 1
            && frames.contains(where: { $0.position.map { $0.track == track.number && $0.index >= 2 } ?? false })
        {
            let full = try reader.readQ(sectors) { done, count in
                progress?(
                    .readingIndexes(
                        track: track.number,
                        progress: ReadProgress(
                            sectorsRead: done, sectors: count, flaggedSectors: 0, unreadableSectors: 0)
                    ))
            }
            // The sampled frames stay where this read got none (a chunk that failed), and no frame counts twice.
            let fullLBAs = Set(full.compactMap(\.position?.lba))
            frames = full + frames.filter { $0.position.map { !fullLBAs.contains($0.lba) } ?? false }
            qReadInFull = true
        }
        var subchannel = SubchannelControl()
        subchannel.add(frames, track: track.number)
        let buffer = read.samples
        // The checksum of the track as if the drive's offset were `shift` samples more.
        func checksum(shiftedBy shift: Int) -> AccurateRipChecksum {
            AccurateRipAccumulator.checksum(
                of: buffer[(margin + shift)..<(margin + shift + length)], isFirstTrack: isFirst, isLastTrack: isLast)
        }

        let known = known(for: track)
        func verification(of checksum: AccurateRipChecksum) -> AccurateRipVerification {
            Self.verification(of: checksum, known: known)
        }

        let samples = Array(buffer[margin..<(margin + length)])
        let trackChecksum = AccurateRipAccumulator.checksum(
            of: samples[...], isFirstTrack: isFirst, isLastTrack: isLast)
        let trackVerification = verification(of: trackChecksum)

        // Find other offsets that match, then check each with the whole track's checksums.
        var shifts = Set<Int>()
        if !known.isEmpty {
            if length >= 451 * CDDA.samplesPerSector {
                let frame450 = AccurateRipOffsetFinder.frame450Offsets(
                    matching: Set(known.map(\.frame450Checksum)), in: buffer, trackLength: length, margin: margin)
                if frame450.count <= Self.maximumFrame450Matches { shifts.formUnion(frame450) }
            }
            if !isFirst && !isLast {
                shifts.formUnion(
                    AccurateRipOffsetFinder.offsets(
                        matching: Set(known.map(\.checksum)), in: buffer, trackLength: length, margin: margin))
            }
        }
        var matchingOffsets = [Int]()
        for shift in shifts.union([0]).sorted() {
            let result = shift == 0 ? trackVerification : verification(of: checksum(shiftedBy: shift))
            if case .accurate = result { matchingOffsets.append(reader.readOffset + shift) }
        }

        return TrackRip(
            track: track, samples: samples, checksum: trackChecksum, verification: trackVerification,
            matchingOffsets: matchingOffsets,
            c2Samples: flagged?.map { $0 - margin }.filter { (0..<length).contains($0) },
            unreadableSamples: read.unreadable.map { $0 - margin }.filter { (0..<length).contains($0) },
            subchannel: subchannel.frames > 0 ? subchannel : nil, qPositions: frames.compactMap(\.position),
            qReadInFull: qReadInFull)
    }
}
