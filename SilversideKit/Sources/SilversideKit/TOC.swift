/// The table of contents of a disc. All positions are LBAs, where LBA 0 is the
/// start of the program area (MSF 00:02:00).
public struct TOC: Equatable, Sendable {
    public struct Track: Equatable, Sendable {
        public enum Kind: Sendable {
            case audio
            case data
        }

        public var number: Int
        public var startLBA: Int
        public var kind: Kind
        public var session: Int
        public var hasPreEmphasis: Bool
        public var isCopyPermitted: Bool
        /// Four-channel audio: in early versions of the standard, but no released disc is known to
        /// use it. IEC 60908 (1999) gives the bit to broadcasting use.
        public var isFourChannel: Bool

        public init(
            number: Int,
            startLBA: Int,
            kind: Kind = .audio,
            session: Int = 1,
            hasPreEmphasis: Bool = false,
            isCopyPermitted: Bool = false,
            isFourChannel: Bool = false
        ) {
            self.number = number
            self.startLBA = startLBA
            self.kind = kind
            self.session = session
            self.hasPreEmphasis = hasPreEmphasis
            self.isCopyPermitted = isCopyPermitted
            self.isFourChannel = isFourChannel
        }
    }

    public let tracks: [Track]

    /// The start of the last lead-out on the disc.
    public let leadOutLBA: Int

    public init(tracks: [Track], leadOutLBA: Int) throws(TOCError) {
        guard let first = tracks.first, let last = tracks.last else { throw .noTracks }
        guard tracks.count <= 99, first.number >= 1,
            zip(tracks, tracks.dropFirst()).allSatisfy({ $1.number == $0.number + 1 })
        else { throw .invalidTrackNumbers(tracks.map(\.number)) }
        guard first.startLBA >= 0 else { throw .invalidStart(track: first.number) }
        for (previous, track) in zip(tracks, tracks.dropFirst()) {
            guard track.startLBA > previous.startLBA, track.session >= previous.session else {
                throw .invalidStart(track: track.number)
            }
        }
        guard leadOutLBA > last.startLBA else { throw .invalidLeadOut }
        // On an enhanced CD, the audio session must end after its last track starts.
        if let index = Self.dataSessionIndex(of: tracks) {
            guard tracks[index].startLBA - CDDA.sessionGapSectors > tracks[index - 1].startLBA else {
                throw .invalidStart(track: tracks[index].number)
            }
        }
        self.tracks = tracks
        self.leadOutLBA = leadOutLBA
    }

    /// The index of the first track of a later session that starts with data after the audio
    /// (Blue Book "CD Extra"): usually the last track, but a copy-protected disc can have an
    /// audio track after it in that session (Switchfoot *Nothing Is Sound*, Sparrow SPD 44952:
    /// a data track 13, then a track 14 of 31 sectors that no drive here reads).
    static func dataSessionIndex(of tracks: [Track]) -> Int? {
        guard let index = tracks.indices.dropFirst().first(where: { tracks[$0].session > tracks[$0 - 1].session }),
            tracks[index].kind == .data, tracks[..<index].contains(where: { $0.kind == .audio })
        else { return nil }
        return index
    }

    /// Makes an audio-only TOC from track start LBAs. Tracks are numbered from 1.
    public init(audioTrackStarts: [Int], leadOutLBA: Int) throws(TOCError) {
        let tracks = audioTrackStarts.enumerated().map { Track(number: $0.offset + 1, startLBA: $0.element) }
        try self.init(tracks: tracks, leadOutLBA: leadOutLBA)
    }

    public var audioTracks: [Track] { tracks.filter { $0.kind == .audio } }

    /// True if the audio is followed by a later session that starts with data (Blue Book "CD
    /// Extra"), whatever comes after that data track (`dataSessionIndex`).
    public var isEnhanced: Bool { Self.dataSessionIndex(of: tracks) != nil }

    /// The end of the audio session. On an enhanced CD, this is before the session gap.
    public var audioLeadOutLBA: Int {
        Self.dataSessionIndex(of: tracks).map { tracks[$0].startLBA - CDDA.sessionGapSectors } ?? leadOutLBA
    }

    /// The tracks of the audio session: on an enhanced CD, those before its data session; else
    /// every track. MusicBrainz's disc ID counts these, and a release's disc lists their audio.
    public var audioSessionTracks: ArraySlice<Track> {
        Self.dataSessionIndex(of: tracks).map { tracks[..<$0] } ?? tracks[...]
    }

    /// The audio tracks of the audio session: the ones a drive reads, and the ones a release's
    /// disc lists (an audio track after an enhanced CD's data track is in neither). AccurateRip
    /// counts every audio track (`audioTracks`).
    public var sessionAudioTracks: [Track] { audioSessionTracks.filter { $0.kind == .audio } }

    /// The sectors that hold audio and that a drive reads as audio: the program area up to
    /// the audio lead-out, less any data track. The gap before track 1 is included. On a
    /// mixed-mode disc the data track is left out; on an enhanced CD, the session gap and
    /// the data session are. A read elsewhere fails with an I/O error.
    public var audioAreas: [Range<Int>] {
        var areas = [Range<Int>]()
        var start = 0
        for track in tracks where track.kind == .data && track.startLBA < audioLeadOutLBA {
            let range = sectorRange(of: track)
            if range.lowerBound > start { areas.append(start..<range.lowerBound) }
            start = min(range.upperBound, audioLeadOutLBA)
        }
        if audioLeadOutLBA > start { areas.append(start..<audioLeadOutLBA) }
        return areas
    }

    public func track(_ number: Int) -> Track? {
        let index = number - tracks[0].number
        return tracks.indices.contains(index) ? tracks[index] : nil
    }

    /// The sectors of a track, up to the start of the next track. The next track's
    /// pregap (index 00) is in this range, as AccurateRip expects.
    public func sectorRange(of track: Track) -> Range<Int> {
        let index = track.number - tracks[0].number
        precondition(tracks.indices.contains(index) && tracks[index] == track, "Track is not in this TOC")
        let end: Int
        if index == tracks.count - 1 {
            end = leadOutLBA
        } else if let data = Self.dataSessionIndex(of: tracks), index == data - 1 {
            end = audioLeadOutLBA
        } else {
            end = tracks[index + 1].startLBA
        }
        return track.startLBA..<end
    }
}

extension TOC {
    /// Parses a full TOC (MMC READ TOC format 0010b) with binary MSF addresses, as
    /// `DKIOCCDREADTOC` returns it for `kCDTOCFormatTOC`. Some drives give the track numbers
    /// and addresses in BCD, as they are on the disc (track 10 as 0x10): a TOC whose track
    /// numbers fail as binary, and run in order as BCD, is read as BCD, as macOS's driver does.
    public init(fullTOC bytes: [UInt8]) throws(TOCError) {
        do {
            try self.init(fullTOCBytes: bytes)
        } catch .invalidTrackNumbers(let numbers) {
            guard let decoded = Self.decodingBCD(bytes), let toc = try? TOC(fullTOCBytes: decoded) else {
                throw .invalidTrackNumbers(numbers)
            }
            self = toc
        }
    }

    /// A full TOC with its ADR 1 descriptors' points and addresses taken from BCD, the way
    /// IOSCSIMultimediaCommandsDevice converts them: an A0 or A1 point's PMIN (a track number),
    /// another point's number and PMSF. Nil if one of those bytes is not BCD.
    static func decodingBCD(_ bytes: [UInt8]) -> [UInt8]? {
        func binary(_ byte: UInt8) -> UInt8? {
            byte >> 4 <= 9 && byte & 0x0F <= 9 ? (byte >> 4) * 10 + (byte & 0x0F) : nil
        }
        guard bytes.count >= 4 else { return nil }
        var decoded = bytes
        let end = min(bytes.count, 2 + (Int(bytes[0]) << 8 | Int(bytes[1])))
        for start in stride(from: 4, to: end - 10, by: 11) where bytes[start + 1] >> 4 == 1 {
            let point = bytes[start + 3]
            let fields = point == 0xA0 || point == 0xA1 ? [8] : [8, 9, 10] + (point <= 0x99 ? [3] : [])
            for field in fields {
                guard let value = binary(bytes[start + field]) else { return nil }
                decoded[start + field] = value
            }
        }
        return decoded
    }

    private init(fullTOCBytes bytes: [UInt8]) throws(TOCError) {
        guard bytes.count >= 4 else { throw .malformed }
        let end = min(bytes.count, 2 + (Int(bytes[0]) << 8 | Int(bytes[1])))
        var tracks = [Track]()
        var leadOut: (session: Int, lba: Int)?
        // Each 11-byte descriptor: session, ADR and control, TNO, point, MSF, zero, PMSF.
        for start in stride(from: 4, to: end - 10, by: 11) {
            let session = Int(bytes[start])
            let adr = bytes[start + 1] >> 4
            let control = bytes[start + 1] & 0x0F
            let point = bytes[start + 3]
            let minute = Int(bytes[start + 8])
            let second = Int(bytes[start + 9])
            let frame = Int(bytes[start + 10])
            let lba = (minute * 60 + second) * CDDA.sectorsPerSecond + frame - CDDA.leadInSectors
            guard adr == 1 else { continue }
            switch point {
            case 1...99:
                let isData = control & 0x04 != 0
                tracks.append(
                    Track(
                        number: Int(point), startLBA: lba, kind: isData ? .data : .audio, session: session,
                        hasPreEmphasis: !isData && control & 0x01 != 0, isCopyPermitted: control & 0x02 != 0,
                        isFourChannel: !isData && control & 0x08 != 0))
            case 0xA2 where session >= (leadOut?.session ?? 0):
                leadOut = (session, lba)
            default:
                break
            }
        }
        guard let leadOut else { throw .malformed }
        try self.init(tracks: tracks.sorted { $0.number < $1.number }, leadOutLBA: leadOut.lba)
    }
}

public enum TOCError: Error, Equatable, CustomStringConvertible {
    case malformed
    case noTracks
    /// The track numbers, as the TOC lists them in order.
    case invalidTrackNumbers([Int])
    case invalidStart(track: Int)
    case invalidLeadOut

    public var description: String {
        switch self {
        case .malformed: "The drive's table of contents is cut short, or has no end of the disc."
        case .noTracks: "The drive's table of contents lists no tracks."
        case .invalidTrackNumbers(let numbers):
            "The drive's table of contents numbers the tracks "
                + numbers.map(String.init).joined(separator: ", ")
                + ". They must run from 1 with no gap or repeat."
        case .invalidStart(let track):
            "The drive's table of contents gives track \(track) a start that is not possible."
        case .invalidLeadOut: "The drive's table of contents puts the end of the disc before its last track."
        }
    }
}
