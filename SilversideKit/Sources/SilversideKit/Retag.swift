import Foundation

/// The user's own cover for a release, kept by release ID beside the album edits, so that
/// every disc of a set gets it and a later rip of the same release finds it. One file for
/// each release, "<id>.jpg" or ".png", in Application Support. For a box set whose discs
/// each have their own sleeve in the Cover Art Archive, "<id>.sleeves" says that each disc
/// takes its sleeve (see `CoverArtImage.sleeve`); the cover, if any, stays the set's.
/// "<id>.source" names the disc the cover was chosen on, so that No Release forgets only a
/// cover that came from its own disc.
public struct ReleaseCoverStore: Sendable {
    public let folder: URL

    public init(
        folder: URL = DriveProfileStore.defaultDirectory.appending(path: "ReleaseCovers", directoryHint: .isDirectory)
    ) {
        self.folder = folder
    }

    private func files(for releaseID: String) -> [URL] {
        ["jpg", "png"].map { folder.appending(path: "\(Self.name(releaseID)).\($0)") }
    }

    private func sleevesFile(for releaseID: String) -> URL {
        folder.appending(path: "\(Self.name(releaseID)).sleeves")
    }

    private func artworkFile(for releaseID: String) -> URL {
        folder.appending(path: "\(Self.name(releaseID)).artwork")
    }

    private func sourceFile(for releaseID: String) -> URL {
        folder.appending(path: "\(Self.name(releaseID)).source")
    }

    private static func name(_ releaseID: String) -> String {
        releaseID.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
    }

    /// True if each disc of the release takes its own sleeve from the Cover Art Archive.
    public func usesDiscSleeves(releaseID: String) -> Bool {
        FileManager.default.fileExists(atPath: sleevesFile(for: releaseID).path)
    }

    /// Each disc of the release takes its own sleeve from now on (or, with `false`, the set's cover).
    public func useDiscSleeves(_ uses: Bool, releaseID: String) throws {
        let file = sleevesFile(for: releaseID)
        if uses {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data().write(to: file)
        } else if FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }

    /// The other release whose Cover Art Archive images the release takes, front cover and
    /// artwork alike, when it has none of its own or the user liked another edition's better.
    public func artworkRelease(forReleaseID releaseID: String) -> String? {
        (try? String(contentsOf: artworkFile(for: releaseID), encoding: .utf8))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The release takes `other`'s images from now on, in place of a cover kept for it and
    /// its discs' sleeves.
    public func useArtwork(ofRelease other: String, forReleaseID releaseID: String) throws {
        try forget(releaseID: releaseID)
        guard other != releaseID else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(other.utf8).write(to: artworkFile(for: releaseID), options: .atomic)
    }

    public func cover(forReleaseID releaseID: String) -> CoverImage? {
        files(for: releaseID).lazy.compactMap { try? Data(contentsOf: $0) }.first.map(CoverImage.init)
    }

    /// Keeps a cover for every disc of the release, in place of any disc's own sleeve. `disc`
    /// is the TOC (`RipReport.toc`, CTDB's string) of the disc it was chosen on, if any.
    public func remember(_ cover: CoverImage, forReleaseID releaseID: String, fromDisc disc: String?) throws {
        guard let fileExtension = cover.fileExtension else { throw CoverArtError.unknownFormat }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try forget(releaseID: releaseID)
        try cover.data.write(to: files(for: releaseID).first { $0.pathExtension == fileExtension }!, options: .atomic)
        if let disc { try Data(disc.utf8).write(to: sourceFile(for: releaseID), options: .atomic) }
    }

    /// The TOC of the disc the release's cover was chosen on. Nil when no cover is kept, or
    /// it was kept before 0.9.6 or not on a disc.
    public func coverSource(forReleaseID releaseID: String) -> String? {
        guard cover(forReleaseID: releaseID) != nil else { return nil }
        return (try? String(contentsOf: sourceFile(for: releaseID), encoding: .utf8)).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Forgets the cover, the other release's artwork, and the discs' sleeves: the release
    /// takes the archive's main front again.
    public func forget(releaseID: String) throws {
        for file in files(for: releaseID) + [artworkFile(for: releaseID), sourceFile(for: releaseID)]
        where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
        try useDiscSleeves(false, releaseID: releaseID)
    }
}

/// What a library update does with a disc's own cover (a box set's sleeve, "cover (Disc 2).jpg").
public enum DiscCoverChange: Sendable {
    /// Leaves it as it is.
    case keep
    /// The disc's files embed this, in place of the album's cover.
    case set(CoverImage)
    /// The disc takes the album's cover again.
    case remove
}

/// What a library update did to an encoded album.
public struct LibraryUpdate: Sendable {
    /// The encoded files, with their names after the update, in track order.
    public var files: [URL]
    /// Files and folders that were renamed or moved.
    public var renamed: Int
    /// The album folder after the update; nil when the rip has not been encoded.
    public var albumFolder: URL?
    /// The rip's report after the update: its disc.json, or the album folder's report, which
    /// moves with the album folder.
    public var report: URL
    /// The album folder, when it moved as a whole (or merged into another): the other discs
    /// of a set in it moved too, and their album reports with it.
    public var movedFolder: (from: URL, to: URL)?

    /// `file` where the moves put it: a report in a folder that moved is in its new place.
    public static func following(_ file: URL, moves: [(from: URL, to: URL)]) -> URL {
        var file = file
        for move in moves {
            let from = move.from.standardizedFileURL.path
            let path = file.standardizedFileURL.path
            guard path.hasPrefix(from + "/") else { continue }
            file = URL(filePath: move.to.standardizedFileURL.path + path.dropFirst(from.count))
        }
        return file
    }
}

extension DiscEncoder {
    /// Writes a new cover, and the current names, into an encoded album's files (see `updateLibrary`).
    @discardableResult
    public func retag(
        reportAt file: URL, cover: CoverImage? = nil, remember: Bool = true, discCover: DiscCoverChange = .keep,
        library: URL? = nil
    ) throws -> [URL] {
        try updateLibrary(reportAt: file, cover: cover, remember: remember, discCover: discCover, library: library)
            .files
    }

    /// Brings an encoded album up to date with the release's current names and cover, without
    /// touching the audio: the tags of every file are written again, files and the album
    /// folder are renamed as the templates now name them, the CUE sheet is written again,
    /// and the reports record it. The names are the release's with the edits kept for it
    /// (`ReleaseEditsStore`, which every disc of a set shares) over the rip's own, so a change
    /// made on one disc reaches the others. `file` is a rip's `disc.json`, or the album
    /// folder's "Rip Report.json" after the rip's files were deleted. A new `cover` replaces
    /// the cover file in the rip's folder and the album's, and is kept for the release (unless
    /// `remember` is false, as when the archive's own cover is put back), as chosen on this
    /// disc unless `forWholeSet`: a cover chosen for a set has no one disc that owns it, so No
    /// Release on one of its discs leaves it (`ReleaseCoverStore.coverSource`). `discCover` sets or
    /// removes the disc's own cover, which its files embed in place of the album's. A rip's `disc.json`
    /// records its encoding only when the rip itself encoded; for one encoded later, the album
    /// folder in `library`, named as this encoder names it, is looked at. A rip not yet
    /// encoded gets the cover file only. `encoding`, if given, is the album's encoding record
    /// for a disc.json that lacks one.
    public func updateLibrary(
        reportAt file: URL, cover: CoverImage? = nil, remember: Bool = true, forWholeSet: Bool = false,
        discCover: DiscCoverChange = .keep, library: URL? = nil, editsStore: ReleaseEditsStore = ReleaseEditsStore(),
        coverStore: ReleaseCoverStore = ReleaseCoverStore(), encoding found: RipReport.Encoding? = nil
    ) throws -> LibraryUpdate {
        var report = try RipReport.read(from: file)
        let folder = file.deletingLastPathComponent()
        let isRipFolder = file.lastPathComponent == "disc.json"
        guard let original = report.release else { throw EncodingError.noRelease(folder) }
        let toc = try TOC(ctdbTOCString: report.toc)

        // The names: the rip's edits, with the release's kept album names on top.
        let edits = MetadataEdits.current(forReportAt: file, release: original, store: editsStore)
        var release = edits.applied(to: original, toc: toc)
        guard let medium = release.medium(for: toc) else { throw EncodingError.unknownMedium(folder) }
        let discPart = release.media.count > 1 ? " (Disc \(medium.position))" : ""

        if report.encoding == nil {
            report.encoding =
                found
                ?? library.flatMap {
                    encodingByName(reportAt: file, release: original, named: release, toc: toc, library: $0)
                }
        }
        var albumFolder = report.encoding.map { URL(filePath: $0.folder, directoryHint: .isDirectory) }
        // A decoded copy beside the album keeps its title's suffix, and so its own folder; so
        // does an album that keeps a DTS stream, " (DTS 5.1)".
        release.title += (report.encoding?.titleSuffix ?? "") + (report.encoding?.albumSuffix ?? "")

        var renamed = 0
        var movedFolder: (from: URL, to: URL)?

        // The album folder, as the templates name it now. A set shares one folder, so a move
        // into a folder that exists merges into it. A folder that another release's rip shares
        // (another edition, encoded into it before its names changed) keeps that rip's files:
        // only this rip's go.
        if let encoding = report.encoding, let current = albumFolder, let library, let first = medium.tracks.first {
            let values = metadata(release: release, medium: medium, track: first, isrc: nil).nameValues
            let planned = library.appending(path: folderTemplate.name(values), directoryHint: .isDirectory)
            if planned.standardizedFileURL != current.standardizedFileURL,
                FileManager.default.fileExists(atPath: current.path)
            {
                if Self.otherRelease(in: current, than: original.id) != nil {
                    try Self.moveOwnFiles(of: encoding, discPart: discPart, from: current, to: planned)
                } else if FileManager.default.fileExists(atPath: planned.path) {
                    try Self.mergeAlbum(from: current, into: planned)
                    movedFolder = (current, planned)
                } else {
                    try FileManager.default.createDirectory(
                        at: planned.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try FileManager.default.moveItem(at: current, to: planned)
                    movedFolder = (current, planned)
                }
                albumFolder = planned
                renamed += 1
            } else if planned.standardizedFileURL != current.standardizedFileURL,
                let there = try? RipReport.read(from: planned.appending(path: "Rip Report\(discPart).json")),
                there.release?.id == original.id, RipHistory.sameRip(there, report)
            {
                // Another disc of the set moved the folder, with this disc's files, already: the
                // report there is this rip's, of this release. A disc of the same TOC there is not
                // enough, as another edition's or another rip's files are not this rip's to tag.
                albumFolder = planned
            }
        }

        // The cover: the new one into every folder the album has, else the one there already.
        // It goes after the move, so that a folder this rip leaves keeps the other rip's cover.
        var coverFile: URL?
        if let cover {
            for destination in [isRipFolder ? folder : nil, albumFolder].compactMap({ $0 })
            where FileManager.default.fileExists(atPath: destination.path) {
                for old in ["cover.jpg", "cover.png"].map({ destination.appending(path: $0) })
                where FileManager.default.fileExists(atPath: old.path) {
                    try FileManager.default.removeItem(at: old)
                }
                coverFile = try cover.write(to: destination)
            }
            if remember, release.sharesAlbumEdits {
                try coverStore.remember(cover, forReleaseID: release.id, fromDisc: forWholeSet ? nil : report.toc)
            }
        } else {
            coverFile = [albumFolder, folder].compactMap { $0 }
                .flatMap { folder in ["cover.jpg", "cover.png"].map { folder.appending(path: $0) } }
                .first { FileManager.default.fileExists(atPath: $0.path) }
        }
        // The disc's own cover (a box set's sleeve), beside the album's in each folder.
        for destination in [isRipFolder ? folder : nil, albumFolder].compactMap({ $0 })
        where FileManager.default.fileExists(atPath: destination.path) {
            switch discCover {
            case .keep: break
            case .set(let own): try CoverFiles.writeDisc(own, position: medium.position, in: destination)
            case .remove: try CoverFiles.removeDisc(medium.position, in: destination)
            }
        }
        if isRipFolder, !edits.isEmpty { try edits.save(inDiscJSONOf: folder) }
        guard var encoding = report.encoding, let album = albumFolder else {
            return LibraryUpdate(files: [], renamed: 0, albumFolder: nil, report: file)
        }
        coverFile = CoverFiles.embedded(forDisc: medium.position, in: album) ?? coverFile
        let embedded = try coverFile.map { try EmbeddedCover(CoverImage(data: Data(contentsOf: $0))) }

        // ReplayGain: the album's gain is the whole release's once every disc is in the album
        // folder. A record from before histograms were kept is measured from its files.
        if var gain = encoding.replayGain {
            if gain.histogram == nil { gain.histogram = try? Self.measuredHistogram(of: encoding, in: album) }
            let whole = gain.histogram.flatMap {
                Self.releaseGain(of: release, in: album, disc: (medium.position, $0))
            }
            gain.release = whole?.values
            gain.releaseDiscs = whole?.discs
            encoding.replayGain = gain
        }
        if var dynamics = encoding.dynamics {
            dynamics.release = Self.releaseDynamics(of: release, in: album, disc: (medium.position, dynamics))
            encoding.dynamics = dynamics
        }

        // Each file: its name as the template has it now, then its tags.
        let audioTracks = toc.audioTracks
        let lastWritten = encoding.tagKeys.map(Set.init)
        var writtenKeys = Set<String>()
        var files = [URL]()
        var cueTracks = [CueSheet.Track]()
        var hiddenTrackFile: String?
        for index in encoding.files.indices {
            let entry = encoding.files[index]
            var url = album.appending(path: entry.file)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let trackIndex = entry.track == 0 ? 0 : audioTracks.firstIndex { $0.number == entry.track }
            guard let trackIndex, medium.tracks.indices.contains(trackIndex) else {
                throw EncodingError.unknownMedium(folder)
            }
            let track =
                entry.track == 0
                ? medium.hiddenTrack
                    ?? .init(
                        position: 0, number: "0", title: "Hidden Track", length: nil,
                        artistCredit: release.artistCredit,
                        recordingID: nil)
                : medium.tracks[trackIndex]
            let reported = report.tracks.first { $0.number == entry.track }
            let meta = metadata(release: release, medium: medium, track: track, isrc: reported?.isrc)
            let plannedName = trackTemplate.name(meta.nameValues) + "." + url.pathExtension
            if plannedName != entry.file {
                let destination = album.appending(path: plannedName)
                if !FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.moveItem(at: url, to: destination)
                    url = destination
                    encoding.files[index].file = plannedName
                    renamed += 1
                    // The track's CD+G graphics keep its name.
                    if let graphics = encoding.graphicsFiles?.firstIndex(where: { $0.track == entry.track }) {
                        let old = album.appending(path: encoding.graphicsFiles![graphics].file)
                        let new = Self.graphicsFile(of: destination)
                        if FileManager.default.fileExists(atPath: old.path),
                            !FileManager.default.fileExists(atPath: new.path)
                        {
                            try FileManager.default.moveItem(at: old, to: new)
                            encoding.graphicsFiles![graphics].file = new.lastPathComponent
                        }
                    }
                }
            }
            let gain = encoding.replayGain
            let comments =
                meta.vorbisComments + HDCDStatus.tags(report.hdcd, decoded: encoding.hdcdDecoded == true)
                + PreEmphasis.tags(
                    hasPreEmphasis: (entry.track == 0 ? report.tracks.first : reported)?.preEmphasis == true,
                    deEmphasized: encoding.deEmphasizedTracks?.contains(entry.track) == true)
                + (reported?.dts == true ? DTSStream.tags(decoded: encoding.dtsDecoded != nil) : [])
                + ReplayGain.tags(
                    track: gain?.tracks.first { $0.track == entry.track }?.values, album: gain?.albumInTags)
                + (encoding.dynamics?.tags(forTrack: entry.track, ranges: gain != nil) ?? [])
            writtenKeys.formUnion(comments.map { $0.key.uppercased() })
            let coverChanges: Bool
            if case .keep = discCover { coverChanges = cover != nil } else { coverChanges = true }
            var removesCover = false
            if case .remove = discCover { removesCover = embedded == nil }
            switch encoding.format {
            case .flac, .alac, .aac:
                try Self.updateTags(
                    of: url, format: encoding.format, writing: comments, lastWritten: lastWritten, cover: embedded,
                    coverChanges: coverChanges, removingCover: removesCover)
            case .aiff: try ChunkTags.writeAIFF(comments, cover: embedded, to: url)
            case .wav: try ChunkTags.writeWAV(comments, cover: embedded, to: url)
            case .mp3: try ID3Tags.write(comments, cover: embedded, to: url)
            }
            files.append(url)
            if entry.track == 0 {
                hiddenTrackFile = url.lastPathComponent
                continue
            }
            let tocTrack = audioTracks[trackIndex]
            cueTracks.append(
                CueSheet.Track(
                    number: tocTrack.number, file: url.lastPathComponent, sectors: toc.sectorRange(of: tocTrack).count,
                    pregapSectors: reported?.pregapSectors ?? 0, indexes: reported?.indexes ?? [], title: meta.title,
                    performer: meta.vorbisComments.first { $0.key == "ARTIST" }?.value, isrc: reported?.isrc,
                    // The TOC here comes from the report's CTDB TOC string, which has no flags.
                    preEmphasis: (tocTrack.hasPreEmphasis || reported?.preEmphasis == true)
                        && encoding.deEmphasizedTracks?.contains(entry.track) != true,
                    copyPermitted: tocTrack.isCopyPermitted || reported?.isCopyPermitted == true))
        }
        // The graphics of a silent track left out of the album: named as its file would be.
        for (index, graphics) in (encoding.graphicsFiles ?? []).enumerated()
        where !encoding.files.contains(where: { $0.track == graphics.track }) {
            guard let trackIndex = audioTracks.firstIndex(where: { $0.number == graphics.track }),
                medium.tracks.indices.contains(trackIndex)
            else { continue }
            let reported = report.tracks.first { $0.number == graphics.track }
            let meta = metadata(
                release: release, medium: medium, track: medium.tracks[trackIndex], isrc: reported?.isrc)
            let planned = trackTemplate.name(meta.nameValues) + ".cdg"
            let old = album.appending(path: graphics.file)
            let new = album.appending(path: planned)
            if planned != graphics.file, FileManager.default.fileExists(atPath: old.path),
                !FileManager.default.fileExists(atPath: new.path)
            {
                try FileManager.default.moveItem(at: old, to: new)
                encoding.graphicsFiles?[index].file = planned
                renamed += 1
            }
        }
        encoding.folder = album.path
        if !writtenKeys.isEmpty { encoding.tagKeys = writtenKeys.sorted() }
        // The videos of the CD+G graphics keep the album's name.
        for (index, video) in (encoding.videos ?? []).enumerated() {
            let planned = CDGraphicsVideo.fileName(release: release, toc: toc, picture: video.picture)
            let old = album.appending(path: video.file)
            let new = album.appending(path: planned)
            if planned != video.file, FileManager.default.fileExists(atPath: old.path),
                !FileManager.default.fileExists(atPath: new.path)
            {
                try FileManager.default.moveItem(at: old, to: new)
                encoding.videos?[index].file = planned
                renamed += 1
            }
        }

        // The CUE sheet again, under its new name, and the reports. In a folder that another
        // release's rip shares, only the sheets that name this rip's files are its own.
        if Self.otherRelease(in: album, than: original.id) != nil {
            let names = Set(report.encoding?.files.map(\.file) ?? []).union(encoding.files.map(\.file))
            let report = album.appending(path: "Rip Report\(discPart).json")
            for sheet in Self.ownSheets(in: album, naming: names, besides: report) {
                try FileManager.default.removeItem(at: sheet)
            }
        } else {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: album.path)) ?? []
            where name.hasSuffix(".cue") && (discPart.isEmpty || name.hasSuffix(discPart + ".cue")) {
                try FileManager.default.removeItem(at: album.appending(path: name))
            }
        }
        if !cueTracks.isEmpty {
            try writeCueSheet(
                cueTracks, hiddenTrackFile: hiddenTrackFile, release: release, medium: medium, toc: toc,
                mcn: report.mcn, to: album, discPart: discPart)
        }
        let albumReport = album.appending(path: "Rip Report\(discPart).json")
        if FileManager.default.fileExists(atPath: albumReport.path) {
            try encoding.save(inReportAt: albumReport)
            try edits.save(inReportAt: albumReport)
            var shown = report
            shown.release = release
            shown.encoding = encoding
            try shown.writeReadable(to: album.appending(path: "Rip Report\(discPart).md"))
        }
        if isRipFolder, report.encoding != nil { try encoding.save(inReportAt: file) }
        return LibraryUpdate(
            files: files, renamed: renamed, albumFolder: album, report: isRipFolder ? file : albumReport,
            movedFolder: movedFolder)
    }

    /// The encoding of a rip encoded from the terminal, which its disc.json does not record:
    /// the record in the album folder that the templates name, with the names as they are now
    /// (`named`), else as the rip alone had them, else as MusicBrainz has them, since the album
    /// may have been renamed since it was encoded.
    private func encodingByName(
        reportAt file: URL, release original: MusicBrainzRelease, named release: MusicBrainzRelease, toc: TOC,
        library: URL
    ) -> RipReport.Encoding? {
        let ripEdits = MetadataEdits.read(fromReportAt: file) ?? MetadataEdits()
        for candidate in [release, ripEdits.applied(to: original, toc: toc), original] {
            guard let medium = candidate.medium(for: toc), let first = medium.tracks.first else { continue }
            let discPart = candidate.media.count > 1 ? " (Disc \(medium.position))" : ""
            let values = metadata(release: candidate, medium: medium, track: first, isrc: nil).nameValues
            let album = library.appending(path: folderTemplate.name(values), directoryHint: .isDirectory)
            let saved = album.appending(path: "Rip Report\(discPart).json")
            if let encoding = (try? RipReport.read(from: saved))?.encoding { return encoding }
        }
        return nil
    }

    /// Puts the release as MusicBrainz has it now in a rip's report, and in its album folder's
    /// report: a disc ID added there since the rip, or names changed. The rip's own edits stay,
    /// and nothing else changes; `updateLibrary` then brings the files up to date with new names.
    /// Throws if `release` is not the report's release, or has no disc that fits the rip's.
    /// A rip encoded from the terminal has no record of its encoding in its disc.json; its album
    /// folder is then the one the templates name in `library`, and the report gets the record.
    public func refreshRelease(
        reportAt file: URL, with release: MusicBrainzRelease, library: URL? = nil,
        editsStore: ReleaseEditsStore = ReleaseEditsStore()
    ) throws {
        let report = try RipReport.read(from: file)
        let folder = file.deletingLastPathComponent()
        guard let original = report.release, original.id == release.id else { throw EncodingError.noRelease(folder) }
        let toc = try TOC(ctdbTOCString: report.toc)
        guard release.medium(for: toc) != nil else { throw EncodingError.notOnRelease(folder) }
        var reports = [file]
        var encoding = report.encoding
        var foundByName = false
        if file.lastPathComponent == "disc.json", encoding == nil, let library {
            let named = MetadataEdits.current(forReportAt: file, release: original, store: editsStore)
                .applied(to: original, toc: toc)
            encoding = encodingByName(reportAt: file, release: original, named: named, toc: toc, library: library)
            foundByName = encoding != nil
        }
        if file.lastPathComponent == "disc.json", let encoding {
            let album = URL(filePath: encoding.folder, directoryHint: .isDirectory)
                .appending(path: "Rip Report\(try Self.discPart(of: report)).json")
            if FileManager.default.fileExists(atPath: album.path) { reports.append(album) }
        }
        for target in reports { try RipReport.update(reportAt: target) { $0.release = release } }
        // The album found by the old names is kept in the rip's report: by the new names, the
        // library update would look for it where it is not yet.
        if foundByName, let encoding { try encoding.save(inReportAt: file) }
    }

    /// Takes an earlier rip of a custom set out of the set: it becomes a disc of its own again
    /// (`MusicBrainzRelease.manual`), as `changeRelease` does, and keeps every name it had in the
    /// set (the set's album names, and its own for its tracks) as its own edits, not in its
    /// release. It keeps its cover. The set itself (`CustomSetStore`) is the caller's to change.
    public func leaveCustomSet(
        reportAt file: URL, library: URL? = nil, editsStore: ReleaseEditsStore = ReleaseEditsStore(),
        coverStore: ReleaseCoverStore = ReleaseCoverStore(), choiceStore: ReleaseChoiceStore = ReleaseChoiceStore()
    ) throws -> LibraryUpdate {
        let report = try RipReport.read(from: file)
        guard let set = report.release, set.isCustomSet else {
            throw EncodingError.noRelease(file.deletingLastPathComponent())
        }
        let toc = try TOC(ctdbTOCString: report.toc)
        let single = MusicBrainzRelease.manual(toc: toc, cdText: report.cdText)
        let current = MetadataEdits.current(forReportAt: file, release: set, store: editsStore)
        let kept = MetadataEdits(
            keeping: current.applied(to: set, toc: toc), genre: current.genre, on: single, toc: toc)
        return try changeRelease(
            reportAt: file, to: single, edits: kept, library: library,
            editsStore: editsStore, coverStore: coverStore, choiceStore: choiceStore)
    }

    /// No Release: the rip's release is another disc's, which MusicBrainz found because its
    /// track lengths nearly fit, and MusicBrainz does not have this disc. The rip becomes a disc
    /// of its own (`MusicBrainzRelease.manual`), as one that leaves a custom set does: it keeps
    /// every name it shows now as its own edits, and its cover, and loses the other release's
    /// IDs, label, barcode, and genre (one the user typed stays). What the rip kept for the other release goes too: its
    /// album edits, and a cover kept there that was chosen on this disc. A cover chosen on a
    /// disc of that release stays: it is that release's. The disc keeps the answer
    /// (`ReleaseChoiceStore.rememberNoRelease`), so that a lookup of it, in a drive or a rip,
    /// chooses no release again.
    public func useNoRelease(
        reportAt file: URL, library: URL? = nil, editsStore: ReleaseEditsStore = ReleaseEditsStore(),
        coverStore: ReleaseCoverStore = ReleaseCoverStore(), choiceStore: ReleaseChoiceStore = ReleaseChoiceStore()
    ) throws -> LibraryUpdate {
        let report = try RipReport.read(from: file)
        let folder = file.deletingLastPathComponent()
        guard let other = report.release, !other.isManual else { throw EncodingError.noRelease(folder) }
        let toc = try TOC(ctdbTOCString: report.toc)
        let single = MusicBrainzRelease.manual(toc: toc, cdText: report.cdText)
        let current = MetadataEdits.current(forReportAt: file, release: other, store: editsStore)
        let kept = MetadataEdits(
            keeping: current.applied(to: other, toc: toc), genre: current.genre, on: single, toc: toc)
        let update = try changeRelease(
            reportAt: file, to: single, edits: kept, library: library,
            editsStore: editsStore, coverStore: coverStore, choiceStore: choiceStore)
        try editsStore.forget(RipIdentity(report: report), forReleaseID: other.id)
        if coverStore.coverSource(forReleaseID: other.id) == report.toc { try coverStore.forget(releaseID: other.id) }
        try choiceStore.rememberNoRelease(forDiscID: toc.musicBrainzDiscID)
        return update
    }

    /// `edits` with a title edit for each track whose title in `old` (the names a rip has now)
    /// differs from the title in `new`, so that the track keeps it.
    static func keepingTitles(
        of old: MusicBrainzRelease, on new: MusicBrainzRelease, toc: TOC, edits: MetadataEdits
    ) -> MetadataEdits {
        var kept = edits
        guard let before = old.medium(for: toc) ?? (old.media.count == 1 ? old.media.first : nil),
            let after = new.medium(for: toc)
        else { return kept }
        for (index, track) in toc.audioTracks.enumerated()
        where index < before.tracks.count && index < after.tracks.count {
            let title = before.tracks[index].title
            kept.setTitle(title == after.tracks[index].title ? nil : title, ofTrack: track.number)
        }
        return kept
    }

    /// Change Release: gives an earlier rip another release that has its disc (another
    /// edition, or a release MusicBrainz found after the rip), and brings its files up to date
    /// as `updateLibrary` does, with no new rip: the tags, the names of the files and the album
    /// folder, and the CUE sheet. The rip's own edits go, as they changed the other release's
    /// names; the album edits kept for the new release apply. The album folder's report gets
    /// the release too, under its new name when the disc's number in the set changes, and the
    /// choice is kept for the disc (`ReleaseChoiceStore`). `cover`, if given, becomes the cover;
    /// else the rip keeps its own. With `keepingTrackEdits`, as for a disc put in a custom set,
    /// whose tracks have the names Silverside gave them, the rip's names for its tracks stay.
    /// With `keepingTrackTitles` (Change Release's Keep My Track Titles), each track keeps the
    /// title it has now, as an edit where the new release names it otherwise; everything else,
    /// the album's names and date, the composers, and the IDs, is the new release's.
    /// With `edits`, these are the rip's edits after the change, in place of all of that.
    /// Throws before it changes anything when no disc of `release` is the rip's, or when the
    /// album folder has another report under the new name.
    public func changeRelease(
        reportAt file: URL, to release: MusicBrainzRelease, keepingTrackEdits: Bool = false,
        keepingTrackTitles: Bool = false, edits: MetadataEdits? = nil, cover: CoverImage? = nil, library: URL? = nil,
        editsStore: ReleaseEditsStore = ReleaseEditsStore(), coverStore: ReleaseCoverStore = ReleaseCoverStore(),
        choiceStore: ReleaseChoiceStore = ReleaseChoiceStore()
    ) throws -> LibraryUpdate {
        let report = try RipReport.read(from: file)
        let folder = file.deletingLastPathComponent()
        guard let original = report.release else { throw EncodingError.noRelease(folder) }
        let toc = try TOC(ctdbTOCString: report.toc)
        guard release.medium(for: toc) != nil else { throw EncodingError.notOnRelease(folder) }
        let isRipFolder = file.lastPathComponent == "disc.json"

        // The album folder's report, under the name the disc has in each release.
        var encoding = report.encoding
        if isRipFolder, encoding == nil, let library {
            let named = MetadataEdits.current(forReportAt: file, release: original, store: editsStore)
                .applied(to: original, toc: toc)
            encoding = encodingByName(reportAt: file, release: original, named: named, toc: toc, library: library)
        }
        let album = isRipFolder ? encoding.map { URL(filePath: $0.folder, directoryHint: .isDirectory) } : folder
        var changed = report
        changed.release = release
        let (oldPart, newPart) = (try Self.discPart(of: report), try Self.discPart(of: changed))
        let albumReport = album.map { $0.appending(path: "Rip Report\(oldPart).json") }.flatMap {
            FileManager.default.fileExists(atPath: $0.path) ? $0 : nil
        }
        let renamedReport = albumReport?.deletingLastPathComponent().appending(path: "Rip Report\(newPart).json")
        if oldPart != newPart, let renamedReport, FileManager.default.fileExists(atPath: renamedReport.path) {
            throw EncodingError.exists(renamedReport)
        }

        // The rip's CUE sheets, which are written again with the new names; a sheet that names
        // only files another report lists too is that rip's, and stays.
        let sheets =
            if let album, let encoding {
                Self.ownSheets(
                    in: album, naming: Set(encoding.files.map(\.file)),
                    besides: albumReport ?? album.appending(path: "Rip Report\(oldPart).json"))
            } else {
                [URL]()
            }
        // What the change replaces, put back if it fails: a file the album folder holds
        // already, for one, leaves the rip as it was.
        let reports = Set([file, albumReport].compactMap { $0?.standardizedFileURL })
        let markdown = albumReport?.deletingPathExtension().appendingPathExtension("md")
        let log = markdown.map(RipReport.eacLogFile(besides:))
        var saved = [URL: Data]()
        for original in Array(reports) + sheets + [markdown, log].compactMap({ $0 }) {
            saved[original] = try? Data(contentsOf: original)
        }
        let audio = (album.flatMap { album in encoding?.files.map { album.appending(path: $0.file) } } ?? [])
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        do {
            // The release in each report, without the rip's own edits (but for its tracks').
            var trackEdits =
                keepingTrackEdits
                ? (MetadataEdits.read(fromReportAt: file) ?? MetadataEdits()).trackLevel : MetadataEdits()
            if keepingTrackTitles {
                // The titles as they are now, before the reports change.
                trackEdits = Self.keepingTitles(
                    of: MetadataEdits.current(forReportAt: file, release: original, store: editsStore)
                        .applied(to: original, toc: toc),
                    on: release, toc: toc, edits: trackEdits)
            }
            if let edits { trackEdits = edits }
            for target in reports {
                try RipReport.update(reportAt: target) { $0.release = release }
                try trackEdits.save(inReportAt: target)
            }
            var updated = file
            if let albumReport, let renamedReport, oldPart != newPart {
                try FileManager.default.moveItem(at: albumReport, to: renamedReport)
                // The Markdown report is written again under the new name, and the log with it.
                if let markdown { try? FileManager.default.removeItem(at: markdown) }
                if let log, FileManager.default.fileExists(atPath: log.path) {
                    try FileManager.default.moveItem(
                        at: log, to: renamedReport.deletingPathExtension().appendingPathExtension("log"))
                }
                if !isRipFolder { updated = renamedReport }
            }
            for sheet in sheets { try FileManager.default.removeItem(at: sheet) }
            let update = try updateLibrary(
                reportAt: updated, cover: cover, remember: false, library: library, editsStore: editsStore,
                coverStore: coverStore, encoding: encoding)
            try choiceStore.remember(release, forDiscID: toc.musicBrainzDiscID)
            return update
        } catch {
            // Put back only while the rip's files are where they were: the moves check every
            // collision first, so a failure there moves nothing. Past them, the files have the
            // new release's names, and the reports must say so.
            guard audio.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else {
                try? choiceStore.remember(release, forDiscID: toc.musicBrainzDiscID)
                throw error
            }
            if let albumReport, let renamedReport, oldPart != newPart,
                FileManager.default.fileExists(atPath: renamedReport.path),
                !FileManager.default.fileExists(atPath: albumReport.path)
            {
                try? FileManager.default.moveItem(at: renamedReport, to: albumReport)
            }
            for (original, data) in saved { try? data.write(to: original, options: .atomic) }
            throw error
        }
    }

    /// The CUE sheets in an album folder that are this rip's: those that name only its files
    /// (`names`), less those that name only files another report there lists too, which can
    /// be that rip's own sheet.
    static func ownSheets(in album: URL, naming names: Set<String>, besides report: URL) -> [URL] {
        let shared = Set(
            RipRemoval.otherReportsFiles(in: album, besides: report).map { URL(filePath: $0).lastPathComponent })
        return CueSheet.sheets(in: album, namingOnly: names).filter { !CueSheet.sheet($0, namesOnly: shared) }
    }

    /// Moves one rip's files out of an album folder that another release's rip shares: its
    /// audio and data tracks, its CUE sheets, and its report. The covers are copied, because
    /// the other rip's files keep theirs. Every collision is checked before anything moves.
    private static func moveOwnFiles(
        of encoding: RipReport.Encoding, discPart: String, from source: URL, to destination: URL
    ) throws {
        let manager = FileManager.default
        // Files that another report in the folder lists too stay for it: this rip gets copies.
        let report = source.appending(path: "Rip Report\(discPart).json")
        let shared = RipRemoval.otherReportsFiles(in: source, besides: report)
        let sharedNames = Set(shared.map { URL(filePath: $0).lastPathComponent })
        var own = RipRemoval.ownFiles(of: encoding, in: source).filter {
            $0.deletingLastPathComponent().standardizedFileURL == source.standardizedFileURL
        }
        own += CueSheet.sheets(in: source, namingOnly: Set(encoding.files.map(\.file)))
        own = own.filter { manager.fileExists(atPath: $0.path) }
        let copying = own.filter {
            shared.contains($0.standardizedFileURL.path)
                || ($0.pathExtension == "cue" && CueSheet.sheet($0, namesOnly: sharedNames))
        }
        var moving = own.filter { !copying.contains($0) }
        moving += ["json", "md", "log"].map { source.appending(path: "Rip Report\(discPart).\($0)") }
        moving = moving.filter { manager.fileExists(atPath: $0.path) }
        let covers = ((try? manager.contentsOfDirectory(atPath: source.path)) ?? [])
            .filter { $0.hasPrefix("cover") && ["jpg", "png"].contains(($0 as NSString).pathExtension) }
            .map { source.appending(path: $0) }
            .filter { !manager.fileExists(atPath: destination.appending(path: $0.lastPathComponent).path) }
        for file in moving + copying {
            let target = destination.appending(path: file.lastPathComponent)
            if manager.fileExists(atPath: target.path) { throw EncodingError.exists(target) }
        }
        try manager.createDirectory(at: destination, withIntermediateDirectories: true)
        for file in moving { try manager.moveItem(at: file, to: destination.appending(path: file.lastPathComponent)) }
        for file in copying + covers {
            try manager.copyItem(at: file, to: destination.appending(path: file.lastPathComponent))
        }
    }

    /// Check every collision before moving anything. Only byte-identical files can be deduplicated.
    private static func mergeAlbum(from source: URL, into destination: URL) throws {
        let manager = FileManager.default
        func children(_ folder: URL) throws -> [URL] {
            try manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])
                .filter { $0.lastPathComponent != ".DS_Store" }
        }
        func isDirectory(_ file: URL) throws -> Bool {
            try file.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        }
        func check(_ source: URL, _ destination: URL) throws {
            for child in try children(source) {
                let target = destination.appending(path: child.lastPathComponent)
                guard manager.fileExists(atPath: target.path) else { continue }
                if try isDirectory(child) && isDirectory(target) {
                    try check(child, target)
                } else if try isDirectory(child) || isDirectory(target)
                    || !manager.contentsEqual(atPath: child.path, andPath: target.path)
                {
                    throw EncodingError.exists(target)
                }
            }
        }
        func move(_ source: URL, _ destination: URL) throws {
            for child in try children(source) {
                let target = destination.appending(path: child.lastPathComponent)
                if !manager.fileExists(atPath: target.path) {
                    try manager.moveItem(at: child, to: target)
                } else if try isDirectory(child) && isDirectory(target) {
                    try move(child, target)
                } else {
                    // Recheck after preflight: another writer may have changed the destination.
                    guard manager.contentsEqual(atPath: child.path, andPath: target.path) else {
                        throw EncodingError.exists(target)
                    }
                    try manager.removeItem(at: child)
                }
            }
            // Never recursively delete a directory that still holds a skipped or newly created file.
            if try children(source).isEmpty {
                try? manager.removeItem(at: source.appending(path: ".DS_Store"))
                guard rmdir(source.path) == 0 else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: source.path])
                }
            }
        }
        try check(source, destination)
        try move(source, destination)
    }

    /// Writes `new` over the tags of a FLAC or MP4 file that Silverside encoded, and keeps the
    /// keys that another program added, with every other block or item
    /// (`TagMerge.removedFromOwnFile`, with the keys Silverside wrote last, `lastWritten`).
    /// A file whose tags are these already is left alone (a library on a network volume is
    /// slow to write), unless `coverChanges`. `cover` is the front cover (nil keeps the file's,
    /// unless `removingCover`). The audio is checked before the file is replaced
    /// (`LibraryAlbumWriter`).
    static func updateTags(
        of url: URL, format: AudioFormat, writing new: [(key: String, value: String)], lastWritten: Set<String>?,
        cover: EmbeddedCover?, coverChanges: Bool, removingCover: Bool
    ) throws {
        let isFLAC = format == .flac
        let existing = try isFLAC ? FLACTags.read(url) : MP4Tags.read(url, every: true).comments
        let removed = TagMerge.removedFromOwnFile(existing, writing: new, lastWritten: lastWritten)
        let merged = TagMerge.merged(existing, writing: new, removing: removed)
        if !coverChanges {
            // An MP4 file's items have their own order, and hold only the keys it has items for.
            let same =
                isFLAC
                ? Self.same(existing, merged)
                : Self.grouped(existing.filter { removed.contains($0.key.uppercased()) })
                    == Self.grouped(new.filter { MP4Tags.writes($0.key) })
            if same { return }
        }
        try LibraryAlbumWriter.rewrite(url, kind: isFLAC ? .flac : .mp4) { data in
            isFLAC
                ? try FLACTags.updating(data, comments: merged, cover: cover, removingCover: removingCover)
                : try MP4Tags.updating(data, removing: removed, adding: new, cover: cover, removingCover: removingCover)
        }
    }

    private static func same(_ a: [(key: String, value: String)], _ b: [(key: String, value: String)]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { $0.key == $1.key && $0.value == $1.value }
    }

    /// Each key's values, in order, by the key in capitals.
    private static func grouped(_ tags: [(key: String, value: String)]) -> [String: [String]] {
        Dictionary(tags.map { ($0.key.uppercased(), [$0.value]) }, uniquingKeysWith: +)
    }

    // MARK: ReplayGain for a set

    /// The album's ReplayGain over every CD of a multi-disc release, from the discs' reports
    /// in `album` ("Rip Report (Disc N).json"), once every CD of the release is encoded there.
    /// Nil before then, for a release of one CD, and when a disc was encoded without
    /// ReplayGain. `disc` stands in for its position's report: the disc being encoded or
    /// updated. A report from before histograms were kept is measured from its files once,
    /// and the histogram is saved in it.
    static func releaseGain(
        of release: MusicBrainzRelease, in album: URL, disc: (position: Int, histogram: ReplayGain.Histogram)?
    ) -> (values: ReplayGain.Values, discs: Int)? {
        let positions = release.cdPositions
        guard positions.count > 1 else { return nil }
        var histograms = [Int: ReplayGain.Histogram]()
        if let disc { histograms[disc.position] = disc.histogram }
        for (file, report) in albumReports(of: release, in: album) {
            guard let position = report.discPosition, histograms[position] == nil, positions.contains(position),
                var encoding = report.encoding
            else { continue }
            guard var gain = encoding.replayGain else { return nil }
            if gain.histogram == nil {
                guard let measured = try? measuredHistogram(of: encoding, in: album) else { return nil }
                gain.histogram = measured
                encoding.replayGain = gain
                try? encoding.save(inReportAt: file)
            }
            histograms[position] = gain.histogram
        }
        guard positions.allSatisfy({ histograms[$0] != nil }),
            let values = ReplayGain.album(of: positions.compactMap { histograms[$0] })
        else { return nil }
        return (values, positions.count)
    }

    /// The dynamics over every CD of a multi-disc release, from the discs' reports in `album`,
    /// as `releaseGain` finds its gain: nil before every CD is encoded there with its dynamics
    /// measured, and for a release of one CD. The DR is the mean of every track's, as for one
    /// disc; the loudness range is over every disc's windows.
    static func releaseDynamics(
        of release: MusicBrainzRelease, in album: URL,
        disc: (position: Int, dynamics: RipReport.Encoding.DynamicsRecord)?
    ) -> RipReport.Encoding.DynamicsRecord.Release? {
        let positions = release.cdPositions
        guard positions.count > 1 else { return nil }
        var discs = [Int: RipReport.Encoding.DynamicsRecord]()
        if let disc { discs[disc.position] = disc.dynamics }
        for (_, report) in albumReports(of: release, in: album) {
            guard let position = report.discPosition, discs[position] == nil, positions.contains(position),
                let encoding = report.encoding
            else { continue }
            guard let dynamics = encoding.dynamics else { return nil }
            discs[position] = dynamics
        }
        let all = positions.compactMap { discs[$0] }
        guard all.count == positions.count else { return nil }
        return .init(
            dynamicRange: DynamicRange.album(of: all.flatMap { $0.tracks.compactMap(\.dynamicRange) }),
            loudnessRange: LoudnessRange.Histogram.range(of: all.map(\.histogram)), discs: positions.count)
    }

    /// The reports of the release's discs in an album folder.
    static func albumReports(of release: MusicBrainzRelease, in album: URL) -> [(file: URL, report: RipReport)] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: album.path)) ?? []
        return names.sorted().compactMap { name in
            guard name.hasPrefix("Rip Report"), name.hasSuffix(".json") else { return nil }
            let file = album.appending(path: name)
            guard let report = try? RipReport.read(from: file), report.release?.id == release.id else { return nil }
            return (file, report)
        }
    }

    /// A disc's blocks, measured from its encoded files.
    static func measuredHistogram(of encoding: RipReport.Encoding, in album: URL) throws -> ReplayGain.Histogram {
        let measured = CTDB.parallelMap(over: encoding.files, lanes: defaultParallelTracks) {
            entry -> Result<ReplayGain.Analysis, any Error>? in
            let file = album.appending(path: entry.file)
            return Result {
                encoding.dtsDecoded != nil
                    ? ReplayGain.analyze(try AudioEncoder.decodeSurround(file))
                    : encoding.hdcdDecoded == true || encoding.deEmphasizedTracks?.contains(entry.track) == true
                        ? ReplayGain.analyze(.wide(try AudioEncoder.decodeWide(file)))
                        : ReplayGain.analyze(try AudioEncoder.decode(file))
            }
        }
        return ReplayGain.Histogram(try measured.map { try $0.get() })
    }

    /// After a disc's encoding: the other discs of its release in the album folder take the
    /// whole release's album gain and dynamics, if they changed (`updateLibrary` writes them).
    /// Each disc that cannot be updated is logged, and the encoding stands.
    func updateReleaseGain(
        _ values: ReplayGain.Values?, dynamics: RipReport.Encoding.DynamicsRecord.Release?,
        of release: MusicBrainzRelease, in album: URL, except position: Int, library: URL
    ) {
        for (file, report) in Self.albumReports(of: release, in: album) {
            guard let other = report.discPosition, other != position, let encoding = report.encoding else { continue }
            let gainChanged = values != nil && encoding.replayGain != nil && encoding.replayGain?.release != values
            let dynamicsChanged =
                dynamics != nil && encoding.dynamics != nil && encoding.dynamics?.release != dynamics
            guard gainChanged || dynamicsChanged else { continue }
            do {
                _ = try updateLibrary(reportAt: file, library: library)
                let whole = RipSet.all(release.cdPositions.count, "discs")
                log(
                    "Disc \(other): "
                        + (values.map { "album gain \($0.gainText), over \(whole)" }
                            ?? "the album's dynamics, over \(whole)"))
            } catch {
                log("Disc \(other): the album gain could not be written: \(error)")
            }
        }
    }

    private func metadata(
        release: MusicBrainzRelease, medium: MusicBrainzRelease.Medium, track: MusicBrainzRelease.Track, isrc: String?
    ) -> TrackMetadata {
        TrackMetadata(
            release: release, medium: medium, track: track, isrc: isrc, liveShowStyle: liveShowStyle,
            plainPunctuation: plainPunctuation, segueMarks: segueMarks, compilationFolder: compilationFolder)
    }
}
