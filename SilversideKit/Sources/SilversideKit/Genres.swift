import Foundation

/// The genres offered for an album beside the field where any genre can be typed: those its
/// release has, those of the user's other albums, and common ones. Each genre is offered once,
/// in the first list that has it, whatever its case.
public struct GenreSuggestions: Equatable, Sendable {
    /// MusicBrainz's genres for the release, the most votes first; for a disc that MusicBrainz
    /// does not know, the one in its CD-Text.
    public var release: [String]
    /// The genres of the user's other albums, in alphabetical order.
    public var used: [String]
    /// The common genres that the other lists do not have.
    public var common: [String]

    public static let commonGenres = [
        "Alternative Rock", "Ambient", "Blues", "Classical", "Country", "Electronic", "Folk", "Funk", "Hip Hop",
        "Jazz", "Latin", "Metal", "Pop", "Punk", "R&B", "Reggae", "Rock", "Soul", "Soundtrack", "World",
    ]

    /// The longest genre that can be typed.
    public static let maximumLength = 40

    /// `release` is the release before the user's edits; `used` is from `used(in:)`.
    public init(release: MusicBrainzRelease?, used: [String]) {
        var seen = Set<String>()
        func new(_ genres: [String]) -> [String] {
            genres.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
        }
        self.release = new([release?.genre].compactMap { $0 } + (release?.genres ?? []))
        self.used = new(used)
        common = new(Self.commonGenres)
    }

    /// The genres among the albums' genres, each once, in alphabetical order. A genre spelled
    /// in more than one case has the spelling that most albums have.
    public static func used(in albums: [String]) -> [String] {
        var counts = [String: [String: Int]]()
        for genre in albums where !genre.isEmpty { counts[genre.lowercased(), default: [:]][genre, default: 0] += 1 }
        return counts.values.compactMap { spellings in
            spellings.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
        }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// A genre as typed, on one line, without spaces around it, and no longer than `maximumLength`.
    public static func genre(typed text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return String(line.trimmingCharacters(in: .whitespaces).prefix(maximumLength))
            .trimmingCharacters(in: .whitespaces)
    }
}
