import SilversideKit
import SwiftUI

/// The tracks of the disc, with their rip status.
struct TrackTable: View {
    @Environment(AppModel.self) private var model
    @Bindable var slot: DriveSlot
    @State private var tableSelection: Set<Int> = []
    /// Tracks whose artist field is open although the track has no artist of its own yet.
    @State private var artistRows: Set<Int> = []
    /// The track field being edited, for Tab to go to the next.
    @FocusState private var focusedName: NameField?
    @AppStorage("driveTrackColumns") private var columns = TableColumnCustomization<DiscInfo.Track>()
    @AppStorage("ripTrackColumns") private var ripColumns = TableColumnCustomization<RipReport.Track>()

    /// The disc's tracks, after row 0 for the gap before track 1 when it may hold a hidden track.
    private var rows: [DiscInfo.Track] {
        guard let disc = slot.disc else { return [] }
        let hidden = disc.hiddenTrackRow(found: slot.rip?.hidden != nil && slot.rip?.hidden != .silence)
        return (hidden.map { [$0] } ?? []) + disc.tracks(from: slot.namesSource)
    }

    var body: some View {
        // Before a rip, the result columns would hold only dashes, so the titles get the room.
        if let rip = slot.rip {
            Table(rows, selection: $tableSelection, columnCustomization: $columns) {
                discColumns
                TableColumn("Status") { track in
                    if track.number == 0 {
                        HiddenTrackStatus(state: rip.hidden)
                    } else {
                        StatusCell(
                            state: rip.trackStates[track.number], ctdb: rip.ctdb, summary: rip.summaries[track.number],
                            showsRereads: columns[visibility: TrackColumns.rereads] != .visible)
                    }
                }
                .width(min: 100, ideal: 180, max: 265)
                .customizationID("status")
                .disabledCustomizationBehavior(.visibility)
                TableColumn("Re-reads") { track in
                    if case .finished(let report)? = rip.trackStates[track.number] {
                        RereadsCell(track: report, ctdb: rip.ctdb)
                    } else {
                        Text("—").foregroundStyle(.secondary)
                    }
                }
                .width(min: 60, ideal: 80, max: 120)
                .customizationID(TrackColumns.rereads)
                .defaultVisibility(.hidden)
                TableColumn("AccurateRip") { track in
                    if track.number == 0 {
                        HiddenTrackStatus.notCovered
                    } else {
                        AccurateRipCell(state: rip.trackStates[track.number])
                    }
                }
                .width(min: 70, ideal: 110, max: 165)
                .customizationID("accurateRip")
                TableColumn("CTDB") { track in
                    if track.number == 0 {
                        HiddenTrackStatus.notCovered
                    } else {
                        CTDBCell(run: rip, number: track.number)
                    }
                }
                .width(min: 60, ideal: 100, max: 160)
                .customizationID("ctdb")
                if rip.encodes {
                    TableColumn("Encoding") { track in
                        EncodeCell(state: rip.encodeStates[track.number], format: rip.encodingFormat)
                    }
                    .width(min: 60, ideal: 90, max: 145)
                    .customizationID("encoding")
                }
            }
            .alternatingRowBackgrounds(.disabled)
            .contextMenu(forSelectionType: Int.self, menu: rowMenu)
            .onChange(of: columns) { TrackColumns.copyVisibility(from: columns, to: &ripColumns) }
            .onDisappear(perform: TrackColumns.forgetWidths)
        } else {
            Table(rows, selection: $tableSelection) {
                discColumns
            }
            .alternatingRowBackgrounds(.disabled)
            .contextMenu(forSelectionType: Int.self, menu: rowMenu)
        }
    }

    /// The columns of the disc itself: the checkbox, the number, the title, and the time.
    @TableColumnBuilder<DiscInfo.Track, Never> private var discColumns: some TableColumnContent<DiscInfo.Track, Never> {
        TableColumn("") { track in
            // The gap before track 1 is ripped with track 1.
            let first = slot.disc?.toc.audioTracks.first?.number ?? 1
            Toggle(
                track.number == 0 ? "Rip the hidden track" : "Rip track \(track.number)",
                isOn: binding(for: track.number == 0 ? first : track.number)
            )
            .labelsHidden()
            .disabled(slot.rip?.isRunning == true || track.number == 0)
            .help(track.number == 0 ? "Ripped with track \(first)" : "")
        }
        .width(24)
        .customizationID("include")
        .disabledCustomizationBehavior(.all)
        TableColumn("") { track in
            if track.number > 0 {
                playButton(track)
            }
        }
        .width(22)
        .customizationID("play")
        .disabledCustomizationBehavior(.all)
        TableColumn("#") { track in
            Text(String(track.number)).foregroundStyle(.secondary).monospacedDigit()
        }
        .width(28)
        .customizationID("number")
        .disabledCustomizationBehavior(.all)
        TableColumn("Title") { track in
            if track.number == 0 {
                HiddenTrackTitle(title: track.title)
            } else {
                titleCell(track)
            }
        }
        .width(min: 120, ideal: 360)
        .customizationID("title")
        .disabledCustomizationBehavior(.visibility)
        TableColumn("Time") { track in
            Text(track.duration).monospacedDigit().foregroundStyle(.secondary)
        }
        .width(52)
        .customizationID("time")
        .disabledCustomizationBehavior(.visibility)
        TableColumn("") { track in
            if let disc = slot.disc, track.number > 0 {
                InfoButton(help: "Track info", debugID: "track\(track.number)") { InfoSection.track(track, disc: disc) }
            }
        }
        .width(22)
        .customizationID("info")
        .disabledCustomizationBehavior(.all)
    }

    private func playButton(_ track: DiscInfo.Track) -> some View {
        PlayButton(player: model.player, source: .disc(slotID: slot.id, track: track.number), isEnabled: canPlay) {
            guard let disc = slot.disc,
                let tocTrack = disc.toc.audioTracks.first(where: { $0.number == track.number })
            else { return }
            model.player.play(
                disc: slot, track: tocTrack, title: track.title,
                subtitle: track.artist ?? disc.shownRelease?.artist ?? slot.name)
        }
    }

    private func titleCell(_ track: DiscInfo.Track) -> some View {
        TrackNameCell(
            number: track.number, canAddArtist: canEdit && canAddArtist(track),
            isSelected: tableSelection.contains(track.number), addArtist: addArtist
        ) {
            if canEdit {
                let title = title(of: track.number, shown: track.title)
                NameTextField(
                    value: title.wrappedValue, field: .title(track.number), focus: $focusedName,
                    tabOrder: { fieldOrder }, pending: slot.pendingNames
                ) { title.wrappedValue = $0 }
                // The artist's field shows when the track has an artist of its own, or on request.
                if !canAddArtist(track) {
                    let artist = artist(of: track.number)
                    NameTextField(
                        value: artist.wrappedValue, prompt: "Track artist", field: .artist(track.number),
                        focus: $focusedName, tabOrder: { fieldOrder }, pending: slot.pendingNames
                    ) { artist.wrappedValue = $0 }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else {
                Text(track.title)
                if let artist = track.artist { Text(artist).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    /// The menu of the rows a right-click is on: a right-click on a name opens the field's own menu.
    @ViewBuilder private func rowMenu(_ numbers: Set<Int>) -> some View {
        if canEdit {
            let tracks = rows.filter { $0.number > 0 && numbers.contains($0.number) }
            TrackNameMenu(
                numbers: tracks.map(\.number),
                canAddArtist: { number in tracks.contains { $0.number == number && canAddArtist($0) } },
                hasEdits: { slot.disc?.edits.tracks[$0] != nil }, addArtist: addArtist, clearEdits: clearEdits)
        }
    }

    /// Puts back MusicBrainz's names for the tracks.
    private func clearEdits(_ numbers: [Int]) {
        for number in numbers {
            slot.disc?.edits.setTitle(nil, ofTrack: number)
            slot.disc?.edits.setArtist(nil, ofTrack: number)
        }
        artistRows.subtract(numbers)
    }

    /// The track has no artist's field yet: no artist of its own, none asked for, not a compilation.
    private func canAddArtist(_ track: DiscInfo.Track) -> Bool {
        track.artist == nil && !artistRows.contains(track.number) && !isCompilation
    }

    /// Opens the tracks' artist fields, and puts the typing in the first.
    private func addArtist(_ numbers: [Int]) {
        artistRows.formUnion(numbers)
        guard let first = numbers.first else { return }
        // The field shows after this update; focused now, it would not be there yet.
        DispatchQueue.main.async { focusedName = .artist(first) }
    }

    /// A track plays while the drive is free: not during a rip, a repair, or a drive test.
    private var canPlay: Bool { slot.disc != nil && slot.rip?.isRunning != true && !slot.isBusy }

    /// Titles are editable from the MusicBrainz names (or the typed-in ones), not while a rip runs.
    private var canEdit: Bool {
        slot.rip?.isRunning != true && slot.namesSource == .musicBrainz && slot.disc?.baseRelease != nil
    }

    /// On a compilation (Various Artists), every track shows its artist's field, to fill in.
    private var isCompilation: Bool { slot.disc?.shownRelease?.isCompilation == true }

    /// The track fields in Tab's order.
    private var fieldOrder: [NameField] {
        let rows = rows
        return NameField.trackOrder(rows.map(\.number).filter { $0 > 0 }) { number in
            rows.first { $0.number == number }?.artist != nil || artistRows.contains(number) || isCompilation
        }
    }

    /// A binding to a track's title edit: the original title clears the edit.
    private func title(of number: Int, shown: String) -> Binding<String> {
        Binding(
            get: { slot.disc.flatMap { $0.edits.tracks[number]?.title ?? $0.baseTitle(ofTrack: number) } ?? shown },
            set: { text in
                let trimmed = text.trimmingCharacters(in: .whitespaces)
                let original = slot.disc?.baseTitle(ofTrack: number)
                slot.disc?.edits.setTitle(trimmed.isEmpty || trimmed == original ? nil : trimmed, ofTrack: number)
            })
    }

    /// A binding to a track's artist edit: empty, or the release's own artist, clears the edit.
    private func artist(of number: Int) -> Binding<String> {
        Binding(
            get: {
                guard let disc = slot.disc else { return "" }
                if let edited = disc.edits.tracks[number]?.artist { return edited }
                // The release's artist for the track, when it is not the album's.
                let artist = disc.baseArtist(ofTrack: number)
                return artist != disc.shownRelease?.artist ? artist ?? "" : ""
            },
            set: { text in
                let trimmed = text.trimmingCharacters(in: .whitespaces)
                let original = slot.disc?.baseArtist(ofTrack: number)
                slot.disc?.edits.setArtist(trimmed.isEmpty || trimmed == original ? nil : trimmed, ofTrack: number)
            })
    }

    private func binding(for number: Int) -> Binding<Bool> {
        Binding(
            get: { slot.selectedTracks.contains(number) },
            set: { if $0 { slot.selectedTracks.insert(number) } else { slot.selectedTracks.remove(number) } })
    }
}

/// The track tables' columns that can be shown and hidden from the header's menu. A choice in
/// a drive's table holds in an earlier rip's table too, and the other way round.
///
/// The widths a user drags hold while the table shows, but not after: SwiftUI's `Table` does
/// not bring them back reliably (macOS 26). With a column's maximum set, a column dragged wider
/// came back at its first width; and widths saved while the window was narrow came back with
/// the result columns at their minimums and the title holding the rest, every time. So a new
/// table starts from the column sizes, which give the result columns the room they need.
enum TrackColumns {
    static let rereads = "rereads"
    static let optional = [rereads, "accurateRip", "ctdb", "encoding"]
    /// The `@AppStorage` keys of the drive's table and of an earlier rip's table.
    static let storageKeys = ["driveTrackColumns", "ripTrackColumns"]

    /// Takes the saved widths out of both tables' customizations, and keeps what columns show
    /// and their order. A customization in a form not known here stays as it is.
    static func forgetWidths() {
        let defaults = UserDefaults.standard
        for key in storageKeys {
            let saved = defaults.data(forKey: key) ?? defaults.string(forKey: key).map { Data($0.utf8) }
            guard let saved, var object = (try? JSONSerialization.jsonObject(with: saved)) as? [String: Any],
                let states = object["perColumnState"] as? [Any]
            else { continue }
            var changed = false
            object["perColumnState"] = states.map { state -> Any in
                guard var state = state as? [String: Any], state["currentWidth"] != nil else { return state }
                state["currentWidth"] = nil
                changed = true
                return state
            }
            guard changed, let data = try? JSONSerialization.data(withJSONObject: object) else { continue }
            if defaults.data(forKey: key) != nil {
                defaults.set(data, forKey: key)
            } else {
                defaults.set(String(decoding: data, as: UTF8.self), forKey: key)
            }
        }
    }

    static func copyVisibility<Source, Target>(
        from source: TableColumnCustomization<Source>, to target: inout TableColumnCustomization<Target>
    ) {
        for id in optional where target[visibility: id] != source[visibility: id] {
            target[visibility: id] = source[visibility: id]
        }
    }
}

/// A track's name fields, with a button that adds an artist to the track, shown while the
/// pointer is over the cell or its row is selected. A right-click on a name opens the text
/// field's own menu, not the row's, so the row's menu cannot be the only way to add one.
struct TrackNameCell<Fields: View>: View {
    var number: Int
    /// The track has no artist's field yet, and its names can be edited.
    var canAddArtist: Bool
    var isSelected: Bool
    /// Opens the artist's field of the tracks given.
    var addArtist: ([Int]) -> Void
    @ViewBuilder var fields: Fields
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) { fields }
            if canAddArtist {
                let shown = isHovered || isSelected
                Button {
                    addArtist([number])
                } label: {
                    Image(systemName: "person.badge.plus").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Add Track Artist")
                .accessibilityLabel("Add an artist to track \(number)")
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(shown)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}

/// The menu of a track table's rows: an artist for the tracks without one, and their edits cleared.
struct TrackNameMenu: View {
    /// The tracks the menu is for, in order; no hidden track.
    var numbers: [Int]
    var canAddArtist: (Int) -> Bool
    var hasEdits: (Int) -> Bool
    var addArtist: ([Int]) -> Void
    var clearEdits: ([Int]) -> Void

    var body: some View {
        let adding = numbers.filter(canAddArtist)
        if !adding.isEmpty {
            Button(adding.count == 1 ? "Add Track Artist" : "Add Track Artists") { addArtist(adding) }
        }
        if !numbers.isEmpty {
            let edited = numbers.filter(hasEdits)
            Button(numbers.count == 1 ? "Clear This Track's Edits" : "Clear These Tracks' Edits") {
                clearEdits(edited)
            }
            .disabled(edited.isEmpty)
        }
    }
}

struct StatusCell: View {
    var state: RipRun.TrackState?
    var ctdb: RipReport.CTDBResult?
    var summary: String?
    var showsRereads = false

    var body: some View {
        switch state {
        case nil:
            Text("Ready").foregroundStyle(.secondary)
        case .queued:
            Text("Queued").foregroundStyle(.secondary)
        case .skipped:
            Text("—").foregroundStyle(.secondary)
        case .reading(let pass, let passes, let fraction):
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(pass == 1 ? "Reading" : "Read \(pass) of up to \(passes)").font(.callout)
                    Spacer()
                    Text("\(Int(fraction * 100))%").font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                SheenProgressBar(fraction: fraction)
            }
        case .rereading(let round, let maximum, let suspects):
            // Two lines, as a read's state has: on one, the column cut off the round.
            VStack(alignment: .leading, spacing: 1) {
                Label("Re-reading \(Format.count(suspects, "sector"))", systemImage: "arrow.clockwise")
                    .font(.callout)
                    .foregroundStyle(Theme.warning)
                Text("Round \(round) of up to \(maximum)").font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .help("Re-reading \(Format.count(suspects, "sector")), round \(round) of up to \(maximum)")
        case .testing(let fraction), .readingIndexes(let fraction):
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(state == .testing(fraction: fraction) ? "Test read" : "Index points").font(.callout)
                    Spacer()
                    Text("\(Int(fraction * 100))%").font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                SheenProgressBar(fraction: fraction)
            }
        case .finished(let track):
            FinishedStatus(track: track, ctdb: ctdb, summary: summary, showsRereads: showsRereads)
        }
    }
}

/// What a finished track came to, in one word: the rule the design asks for, red only when
/// a database said no or reads never agreed and nothing proved the track.
enum TrackVerdict {
    case verified
    case repaired
    /// Read the same each time, but no database can check it.
    case copied
    case notVerified

    init(_ track: RipReport.Track, ctdb: RipReport.CTDBResult?) {
        if track.isProved || ctdb?.provesDisc == true {
            self = track.repairedSamples > 0 ? .repaired : .verified
        } else if track.accurateRip == .notAccurate || !track.unresolvedSectors.isEmpty
            || ctdb?.status == .notVerified || ctdb?.status == .partlyRepaired
        {
            self = .notVerified
        } else {
            self = .copied
        }
    }

    var text: String {
        switch self {
        case .verified: "Verified"
        case .repaired: "Repaired"
        case .copied: "Copied"
        case .notVerified: "Not verified"
        }
    }

    var icon: String {
        switch self {
        case .verified: "checkmark.circle"
        case .repaired: "checkmark.circle.badge.questionmark"
        case .copied: "checkmark"
        case .notVerified: "xmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .verified: Theme.good
        case .repaired: Theme.warning
        case .copied: .secondary
        case .notVerified: Theme.bad
        }
    }
}

struct FinishedStatus: View {
    var track: RipReport.Track
    var ctdb: RipReport.CTDBResult?
    var summary: String?
    /// Re-reads go under the verdict while the table's Re-reads column is hidden.
    var showsRereads = false

    var body: some View {
        let verdict = TrackVerdict(track, ctdb: ctdb)
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                Image(systemName: verdict.icon).foregroundStyle(verdict.color).accessibilityHidden(true)
                Text(verdict.text).foregroundStyle(verdict.color)
            }
            if let note {
                // Re-reads that ended in a verified track are routine, so only a repair or a failure gets a color.
                Text(note).font(.caption).foregroundStyle(
                    verdict == .verified ? AnyShapeStyle(.secondary) : AnyShapeStyle(verdict.color))
            }
        }
        .help(summary ?? help(for: verdict))
        .accessibilityElement(children: .combine)
    }

    /// What the track needed, under its verdict: the samples CTDB repaired, and the re-reads.
    private var note: String? {
        var parts = [String]()
        if track.keptFrom != nil { parts.append("From an earlier rip") }
        if showsRereads {
            let rereads = track.suspectSectors.count
            let unreadable = track.unreadableSectors?.count ?? 0
            if rereads > 0 { parts.append(Format.count(rereads, "sector") + " re-read") }
            if unreadable > 0 { parts.append("\(unreadable) unreadable") }
        }
        // Name the unit: next to "105 sectors re-read", a bare "2,277 repaired" reads as sectors.
        if track.repairedSamples > 0 { parts.append(track.repairedSamples.formatted() + " samples repaired") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func help(for verdict: TrackVerdict) -> String {
        switch verdict {
        case .verified: "The track matches AccurateRip or CUETools DB (CTDB)."
        case .repaired:
            "CTDB's repair data corrected \(Format.count(track.repairedSamples, "sample")) of the track, and the result is verified."
        case .copied: "The reads agree, but no database has this disc to check against."
        case .notVerified: "No database matches the track, and a repair was not possible."
        }
    }
}

/// How many sectors were re-read, as a table cell.
struct RereadsCell: View {
    var track: RipReport.Track
    var ctdb: RipReport.CTDBResult?

    var body: some View {
        let count = track.suspectSectors.count
        let unreadable = track.unreadableSectors?.count ?? 0
        if count == 0 && unreadable == 0 {
            Text("—").foregroundStyle(.secondary)
        } else {
            Text(count > 0 ? Format.count(count, "sector") : "\(unreadable) unreadable")
                .foregroundStyle(TrackVerdict(track, ctdb: ctdb) == .notVerified ? Theme.bad : Theme.warning)
                .help(
                    "\(Format.count(count, "sector")) read differently and were re-read"
                        + (track.rereadRounds > 0 ? " in \(Format.count(track.rereadRounds, "round"))" : "")
                        + (unreadable > 0 ? "; \(unreadable) could not be read" : "")
                        + (track.unresolvedSectors.isEmpty
                            ? "." : "; \(track.unresolvedSectors.count) never agreed."))
        }
    }
}

/// A result that is good: a check mark and plain text. Green is for the verdict alone, so a
/// table of good results stays quiet, and color marks the tracks that need a look.
struct CheckedText: View {
    var text: String
    /// What VoiceOver says in place of the check mark and the text: "Accurate, 200 rips".
    var spoken: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(text).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? text)
    }
}

struct AccurateRipCell: View {
    var state: RipRun.TrackState?

    var body: some View {
        switch state {
        case .finished(let track):
            switch track.accurateRip {
            case .accurate:
                let confidence = track.accurateRipConfidence.map { max($0[0], $0[1]) } ?? 0
                CheckedText(text: String(confidence), spoken: "Accurate, \(confidence) rips")
                    .help(
                        "Accurate: \(confidence) rips in AccurateRip have this track's checksum, at this pressing's offset (the larger of the v1 and v2 counts). AccurateRip stops counting at 200."
                    )
            case .otherPressings:
                CheckedText(text: "Other pressing", spoken: "Accurate at another pressing's offset")
                    .help("Matches AccurateRip at other offsets only, so it is free of errors.")
            case .notAccurate:
                Text("Not accurate").foregroundStyle(Theme.bad)
            case .notInDatabase:
                Text("Not in database").foregroundStyle(.secondary)
            case .noChecksum:
                Text("No checksum").foregroundStyle(.secondary)
                    .help(
                        "AccurateRip has this disc, but no checksum for this track, so it cannot check it. It keeps none for a track that is all silence."
                    )
            }
        case .reading, .rereading:
            Text("Pending").foregroundStyle(.secondary)
        default:
            Text("—").foregroundStyle(.secondary)
        }
    }
}

struct CTDBCell: View {
    var run: RipRun?
    var number: Int

    var body: some View {
        if let run, case .finished(let track) = run.trackStates[number] {
            CTDBResultCell(track: track, ctdb: run.ctdb, isRunning: run.isRunning)
        } else {
            Text("—").foregroundStyle(.secondary)
        }
    }
}

/// A finished track's CTDB result: its own confidence, or the disc's result once the rip has one.
struct CTDBResultCell: View {
    var track: RipReport.Track
    var ctdb: RipReport.CTDBResult?
    var isRunning = false

    var body: some View {
        if let confidence = track.ctdbConfidence, confidence > 0 {
            CheckedText(text: String(confidence), spoken: "Verified, \(confidence) rips")
                .help("Verified: \(confidence) rips in CUETools DB (CTDB) have this track's checksum.")
        } else if let ctdb {
            switch ctdb.status {
            case .verified, .repaired: CheckedText(text: "Verified")
            case .partlyRepaired, .notVerified: Text("Not verified").foregroundStyle(Theme.bad)
            case .notInDatabase: Text("Not in database").foregroundStyle(.secondary)
            case .notChecked: Text("Not checked").foregroundStyle(.secondary)
            }
        } else if isRunning {
            Text("Pending").foregroundStyle(.secondary)
        } else {
            Text("—").foregroundStyle(.secondary)
        }
    }
}

struct EncodeCell: View {
    var state: RipRun.EncodeState?
    var format: AudioFormat?

    var body: some View {
        switch state {
        case .queued:
            Text("Queued").foregroundStyle(.secondary)
        case .encoding:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Encoding")
            }
        case .encoded(let file):
            CheckedText(
                text: format?.rawValue.uppercased() ?? "Encoded",
                spoken: "Encoded" + (format.map { " as \($0.rawValue.uppercased())" } ?? "")
            )
            .help(file.path)
        case .notEncoded:
            Text("Not encoded").foregroundStyle(.secondary)
        case .leftOut:
            Text("Left out").foregroundStyle(.secondary)
                .help("Digital silence: the album has no file for it. A disc image keeps it.")
        case .failed:
            Text("Failed").foregroundStyle(Theme.bad)
        case nil:
            Text("—").foregroundStyle(.secondary)
        }
    }
}

/// The title of row 0, the audio before track 1: a hidden track's name from MusicBrainz, not
/// editable (the encoding names it from the release), and where it is on the disc.
struct HiddenTrackTitle: View {
    var title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            Text("Before track 1").font(.caption).foregroundStyle(.secondary)
        }
        .help(
            "Audio before track 1, where some discs hide a song: a player reaches it only by rewinding from track 1. A rip reads it first and keeps it as track 0 if it is not silence."
        )
    }
}

/// What a rip found before track 1. AccurateRip and CTDB do not cover this audio, so the only
/// check is that two reads agree: no green verdict.
struct HiddenTrackStatus: View {
    var state: RipRun.HiddenState?

    static let notCoveredHelp = "AccurateRip and CTDB do not cover the audio before track 1."

    /// The AccurateRip and CTDB cells of row 0.
    static var notCovered: some View { Text("—").foregroundStyle(.secondary).help(notCoveredHelp) }

    var body: some View {
        switch state {
        case nil:
            Text("—").foregroundStyle(.secondary)
        case .reading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Reading")
            }
        case .kept(let hidden):
            HiddenTrackVerdict(hidden: hidden)
        case .silence:
            Text("Silence").foregroundStyle(.secondary)
                .help("The gap before track 1 is silence, so there is no track to keep.")
        case .unreadable(let sectors):
            Text("Unreadable").foregroundStyle(Theme.warning)
                .help(
                    "\(Format.count(sectors, "sector")) before track 1 could not be read, and the rest is silence. This drive may not read before track 1; another drive may find a hidden track there."
                )
        }
    }
}

/// A kept hidden track: its reads agree, or they do not.
struct HiddenTrackVerdict: View {
    var hidden: RipReport.HiddenTrack

    var body: some View {
        let unreadable = hidden.unreadableSectors?.count ?? 0
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                Image(systemName: hidden.readsAgree ? "checkmark" : "xmark.circle").accessibilityHidden(true)
                Text(hidden.readsAgree ? "Reads agree" : "Reads differ")
            }
            .foregroundStyle(hidden.readsAgree ? AnyShapeStyle(.secondary) : AnyShapeStyle(Theme.bad))
            if unreadable > 0 {
                Text("\(unreadable) unreadable").font(.caption).foregroundStyle(Theme.warning)
            }
        }
        .help(
            (hidden.readsAgree
                ? "\(hidden.reads) reads of the audio before track 1 agree."
                : "\(hidden.reads) reads of the audio before track 1 differ, so it may have errors.")
                + " " + HiddenTrackStatus.notCoveredHelp)
    }
}
