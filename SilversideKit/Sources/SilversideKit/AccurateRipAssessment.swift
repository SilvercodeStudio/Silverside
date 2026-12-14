/// What AccurateRip says of one track's audio, as a rip's report keeps it: the status, the
/// submissions behind a match, and the drive offsets the audio matches at. Each workflow
/// decides what to do with one: Check Again keeps an earlier match when a lookup finds less,
/// a repair checks its changed audio again, and a search of many candidates asks more of a
/// match (`AccurateRipVerification.isProof`).
public struct AccurateRipAssessment: Equatable, Sendable {
    public var status: RipReport.AccurateRipStatus
    /// The submissions for the v1 checksum. 0 unless the track is accurate.
    public var v1 = 0
    /// The submissions for the v2 checksum. 0 unless the track is accurate.
    public var v2 = 0
    /// The drive offsets at which the audio matches.
    public var matchingOffsets: [Int] = []

    public init(status: RipReport.AccurateRipStatus, matchingOffsets: [Int] = []) {
        self.status = status
        self.matchingOffsets = matchingOffsets
    }

    /// A match, with the submissions for each checksum.
    public static func accurate(v1: Int, v2: Int, at offsets: [Int]) -> Self {
        var assessment = Self(status: .accurate, matchingOffsets: offsets)
        assessment.v1 = v1
        assessment.v2 = v2
        return assessment
    }

    /// A read's result, with the offsets at which it matches. A read that matches at other
    /// offsets only is another pressing's, and `unmatched` is the status of a track that
    /// AccurateRip could not check (`RipReport.AccurateRipStatus.unmatched`).
    public init(
        verification: AccurateRipVerification, matchingOffsets: [Int], unmatched: RipReport.AccurateRipStatus
    ) {
        switch verification {
        case .accurate(let v1, let v2): self = .accurate(v1: v1, v2: v2, at: matchingOffsets)
        case .notAccurate:
            self.init(
                status: matchingOffsets.isEmpty ? .notAccurate : .otherPressings, matchingOffsets: matchingOffsets)
        case .notChecked: self.init(status: unmatched, matchingOffsets: matchingOffsets)
        }
    }

    /// A secure rip's result. Reads that agree, and CTDB's word for the track, say nothing
    /// of AccurateRip: such a track is `unmatched`.
    public init(
        secureStatus status: SecureTrackRip.Status, matchingOffsets: [Int], unmatched: RipReport.AccurateRipStatus
    ) {
        switch status {
        case .accurate(let v1, let v2): self = .accurate(v1: v1, v2: v2, at: matchingOffsets)
        case .matchesOtherPressings: self.init(status: .otherPressings, matchingOffsets: matchingOffsets)
        case .verifiedByCTDB, .consistent, .consistentButNotAccurate, .suspect:
            self.init(status: unmatched, matchingOffsets: matchingOffsets)
        }
    }

    /// Checks a track's audio, as Check Again and a repair do: at the rip's offset, else at
    /// another pressing's, which takes the disc's audio around the track (`disc`: the audio
    /// from the first audio track on, and where the track starts in it). `index` is the
    /// track's among the audio tracks.
    public static func check(
        _ samples: [UInt32], trackAt index: Int, edges: (isFirst: Bool, isLast: Bool), records: [AccurateRipRecord],
        readOffset: Int, disc: (audio: [UInt32], start: Int)?
    ) -> Self {
        let known = records.entries(forTrackAt: index)
        let checksum = AccurateRipAccumulator.checksum(
            of: samples[...], isFirstTrack: edges.isFirst, isLastTrack: edges.isLast)
        if case .accurate(let v1, let v2) = TrackRipper.verification(of: checksum, known: known) {
            return .accurate(v1: v1, v2: v2, at: [readOffset])
        }
        if let disc,
            let shift = DiscRepairer.otherPressingShift(
                of: disc.audio, start: disc.start, length: samples.count, edges: edges, known: known)
        {
            return Self(status: .otherPressings, matchingOffsets: [readOffset + shift])
        }
        return Self(status: .unmatched(trackAt: index, records: records))
    }
}

extension RipReport.Track {
    /// Records what AccurateRip says of the track's audio, in place of what it said before.
    public mutating func record(_ assessment: AccurateRipAssessment) {
        accurateRip = assessment.status
        accurateRipConfidence = assessment.status == .accurate ? [assessment.v1, assessment.v2] : nil
        matchingOffsets = assessment.matchingOffsets
    }
}
