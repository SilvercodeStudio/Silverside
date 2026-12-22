import Foundation
import Testing

@testable import SilversideKit

struct GenreTests {
    private func release(genre: String?, genres: [String]?) throws -> MusicBrainzRelease {
        var release = MusicBrainzRelease.manual(toc: try TOC(audioTrackStarts: [0, 75], leadOutLBA: 150))
        release.genre = genre
        release.genres = genres
        return release
    }

    /// Each genre is offered once, in the first list that has it.
    @Test func offersEachGenreOnce() throws {
        let release = try release(genre: "Big Band", genres: ["Big Band", "Jazz", "Swing"])
        let offered = GenreSuggestions(release: release, used: ["jazz", "Rock", "Zydeco"])
        #expect(offered.release == ["Big Band", "Jazz", "Swing"])
        #expect(offered.used == ["Rock", "Zydeco"])
        #expect(!offered.common.contains("Jazz") && !offered.common.contains("Rock"))
        #expect(offered.common.contains("Blues"))
        // A release saved before its other genres were kept, and none at all.
        #expect(GenreSuggestions(release: try self.release(genre: "Jazz", genres: nil), used: []).release == ["Jazz"])
        #expect(GenreSuggestions(release: nil, used: []).common == GenreSuggestions.commonGenres)
        #expect(GenreSuggestions.commonGenres.count == 20)
    }

    @Test func usesTheMostCommonSpelling() {
        #expect(GenreSuggestions.used(in: ["rock", "Rock", "Rock", "Jazz", ""]) == ["Jazz", "Rock"])
    }

    @Test func cleansATypedGenre() {
        #expect(GenreSuggestions.genre(typed: "  Gypsy Jazz ") == "Gypsy Jazz")
        #expect(GenreSuggestions.genre(typed: "A\nB") == "A B")
        #expect(GenreSuggestions.genre(typed: String(repeating: "x", count: 50)).count == 40)
        #expect(GenreSuggestions.genre(typed: "   ").isEmpty)
    }

    @Test func ordersMusicBrainzGenresByVotes() {
        let group = [("non-music", 3), ("jazz", 1), ("big band", 2)].map { (name: $0.0, count: $0.1) }
        let release = [("swing", 5), ("jazz", 1)].map { (name: $0.0, count: $0.1) }
        // The release group's top genre is the album's, so it is first.
        #expect(MusicBrainzRelease.allGenres([group, release]) == ["Big Band", "Swing", "Jazz", "Non-Music"])
        #expect(MusicBrainzRelease.allGenres([nil, []]).isEmpty)
    }

    /// The user's genre goes into the tags, and every disc of the release gets it.
    @Test func editsTheGenre() throws {
        let toc = try TOC(audioTrackStarts: [0, 75], leadOutLBA: 150)
        let release = try release(genre: "Big Band", genres: nil)
        let edits = MetadataEdits(genre: "Jazz")
        #expect(!edits.isEmpty && edits.albumLevel == edits)
        #expect(edits.applied(to: release, toc: toc).genre == "Jazz")
        #expect(MetadataEdits().applied(to: release, toc: toc).genre == "Big Band")
        #expect(MetadataEdits(genre: "Rock").merged(with: edits).genre == "Jazz")
        var copy = MetadataEdits()
        copy.apply(changesFrom: MetadataEdits(), to: edits)
        #expect(copy == edits)
        #expect(try JSONDecoder().decode(MetadataEdits.self, from: JSONEncoder().encode(edits)) == edits)
    }

    /// A disc MusicBrainz does not know has CD-Text's genre, without the disc's own words for it.
    @Test func takesTheGenreFromCDText() throws {
        let toc = try TOC(audioTrackStarts: [0, 75], leadOutLBA: 150)
        var cdText = CDText()
        cdText.genre = "Jazz: Gypsy Swing"
        #expect(MusicBrainzRelease.manual(toc: toc, cdText: cdText).genre == "Jazz")
        cdText.genre = "Gypsy Swing"
        #expect(MusicBrainzRelease.manual(toc: toc, cdText: cdText).genre == "Gypsy Swing")
        #expect(MusicBrainzRelease.manual(toc: toc).genre == nil)
    }
}
