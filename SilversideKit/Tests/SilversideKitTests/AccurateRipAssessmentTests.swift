import Foundation
import Testing

@testable import SilversideKit

/// What AccurateRip says of a track, worked out in one place for the rip, Check Again, and a repair.
struct AccurateRipAssessmentTests {
    @Test func aReadsResultBecomesAStatus() {
        let accurate = AccurateRipAssessment(
            verification: .accurate(v1Confidence: 3, v2Confidence: 5), matchingOffsets: [6, 30], unmatched: .notAccurate
        )
        #expect(accurate == .accurate(v1: 3, v2: 5, at: [6, 30]))
        #expect(accurate.status == .accurate && accurate.v1 == 3 && accurate.v2 == 5)

        // A read that matches at other offsets only is another pressing's.
        #expect(
            AccurateRipAssessment(verification: .notAccurate, matchingOffsets: [], unmatched: .notAccurate).status
                == .notAccurate)
        let other = AccurateRipAssessment(verification: .notAccurate, matchingOffsets: [-24], unmatched: .notAccurate)
        #expect(other.status == .otherPressings && other.matchingOffsets == [-24])
        #expect(
            AccurateRipAssessment(verification: .notChecked, matchingOffsets: [], unmatched: .noChecksum).status
                == .noChecksum)
    }

    /// Reads that agree, and CTDB's word for a track, are no match in AccurateRip.
    @Test func aSecureRipsResultBecomesAStatus() {
        func status(_ rip: SecureTrackRip.Status, offsets: [Int] = []) -> RipReport.AccurateRipStatus {
            AccurateRipAssessment(secureStatus: rip, matchingOffsets: offsets, unmatched: .notInDatabase).status
        }
        #expect(
            AccurateRipAssessment(
                secureStatus: .accurate(v1Confidence: 2, v2Confidence: 0), matchingOffsets: [6],
                unmatched: .notInDatabase)
                == .accurate(v1: 2, v2: 0, at: [6]))
        #expect(status(.matchesOtherPressings(offsets: [-24]), offsets: [-24]) == .otherPressings)
        for rip in [
            SecureTrackRip.Status.verifiedByCTDB(confidence: 9), .consistent, .consistentButNotAccurate, .suspect,
        ] {
            #expect(status(rip) == .notInDatabase)
        }
    }

    /// A new result replaces the earlier one whole: no confidence or offset of a match stays behind.
    @Test func recordsInPlaceOfTheEarlierResult() {
        var track = RipReport.Track(
            number: 1, file: "Track 01.wav", startLBA: 0, sectors: 460, preEmphasis: false, accurateRip: .notInDatabase)
        track.record(.accurate(v1: 3, v2: 5, at: [6]))
        #expect(
            track.accurateRip == .accurate && track.accurateRipConfidence == [3, 5] && track.matchingOffsets == [6])
        track.record(AccurateRipAssessment(status: .notAccurate))
        #expect(track.accurateRip == .notAccurate && track.accurateRipConfidence == nil && track.matchingOffsets == [])
    }

    /// Audio is checked at the rip's offset first, then at another pressing's, which takes
    /// the disc's audio around the track.
    @Test func checksAudioAtTheRipsOffsetThenAnotherPressings() throws {
        let (toc, samples, record) = try TrackRipperTests().disc()
        let sectors = toc.sectorRange(of: toc.audioTracks[1])
        let start = sectors.lowerBound * CDDA.samplesPerSector
        let track = Array(samples[start..<(sectors.upperBound * CDDA.samplesPerSector)])
        func check(_ records: [AccurateRipRecord], wholeDisc: Bool = true) -> AccurateRipAssessment {
            .check(
                track, trackAt: 1, edges: (false, false), records: records, readOffset: 6,
                disc: wholeDisc ? (samples, start) : nil)
        }
        #expect(check([record]) == .accurate(v1: 0, v2: 4, at: [6]))

        // AccurateRip has only a pressing whose audio is 30 samples later.
        let pressing = [UInt32](repeating: 0, count: 30) + samples.dropLast(30)
        let shifted = TrackRipperTests().record(of: pressing, toc: toc)
        #expect(check([shifted]) == AccurateRipAssessment(status: .otherPressings, matchingOffsets: [6 - 30]))
        #expect(check([shifted], wholeDisc: false) == AccurateRipAssessment(status: .notAccurate))
        #expect(check([]) == AccurateRipAssessment(status: .notInDatabase))
    }

    /// One rule says what proves a track: a match in AccurateRip, CTDB's CRC of the track,
    /// or CTDB's entry for the whole disc.
    @Test func provesATrackByEitherDatabase() throws {
        let (toc, _) = try makeDisc(trackSectors: [800, 900])
        func track(_ status: RipReport.AccurateRipStatus, ctdb: Int? = nil, number: Int = 1) -> RipReport.Track {
            var track = RipReport.Track(
                number: number, file: "Track 0\(number).wav", startLBA: 0, sectors: 800, preEmphasis: false,
                accurateRip: status)
            track.ctdbConfidence = ctdb
            return track
        }
        #expect(track(.accurate).isProved && track(.otherPressings).isProved && track(.notAccurate, ctdb: 2).isProved)
        for status in [RipReport.AccurateRipStatus.notAccurate, .notInDatabase, .noChecksum] {
            #expect(!status.isMatch && !track(status).isProved && !track(status, ctdb: 0).isProved)
        }

        let drive = RipReport.Drive(vendor: "V", product: "P", revision: "1", readOffset: 6, offsetSource: "test")
        var report = RipReport(
            drive: drive, secure: true, toc: toc, tracks: [track(.accurate), track(.notAccurate, number: 2)],
            ctdb: .init(status: .notVerified))
        #expect(report.proves(report.tracks[0]) && !report.proves(report.tracks[1]))
        #expect(!report.isVerified && report.unverifiedTracks == [2])
        for status in [RipReport.CTDBResult.Status.verified, .repaired] {
            report.ctdb = .init(status: status)
            #expect(report.ctdb.provesDisc && report.proves(report.tracks[1]) && report.isVerified)
        }
        report.ctdb = .init(status: .partlyRepaired)
        #expect(!report.ctdb.provesDisc && !report.isVerified)
    }
}
