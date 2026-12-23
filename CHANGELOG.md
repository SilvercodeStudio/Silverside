# Changelog

What changed in each version of Silverside, the app and the `silverside`
command-line tool.

## 0.9.13 (not released yet)

## 0.9.12 (2026-12-23)

Adds custom genres and fixes for assigning track artists.

### Added

- **Custom genres:** the header has a Genre field, before a rip and
  after it, and a set's view has one for all its discs. Type any genre, or
  choose one from its menu: the album's genres in MusicBrainz, those of your
  earlier rips, and common ones. An earlier rip's encoded files get the new
  genre; a set's get it with Update the Library. Clear the field to go back
  to MusicBrainz's genre. In the command-line tool, it is
  `silverside metadata --set genre=Jazz`.
- A disc that MusicBrainz does not know gets the genre in its CD-Text, if it
  has one.

### Changed

- The app looks through the rips folder and the library once at a time. Work
  on many rips, such as Check Again, used to start a new look after each rip
  while the others still ran, which was slow with a library on a NAS.
- A question that a rip asks just as you click Stop is no longer shown. It
  used to wait for an answer that the stopped rip did not use.

### Fixed

- Add Track Artist could not be reached: a right-click on a track's title
  opened the text menu instead. A button at the end of the title's column
  now adds a track artist when you point at the row or select it, and a
  right-click elsewhere on the row opens the track's menu, for several
  selected tracks too.
- Change Release could start while other work on the library ran, if that
  work began while MusicBrainz was answering, and both then changed files at
  once. It now says that the release was not changed.

## 0.9.11 (2026-12-02)

Adds fixes and speedups for different drives, and better detection when
new drives are added or turned on.

### Fixed

- Some drives, such as the Plextor PX-712A, could not read a disc's table of
  contents, and the app said "invalidTrackNumbers". Silverside now asks for it
  as macOS does, reads one that a drive gives as on the disc (in BCD), and
  otherwise uses macOS's own copy. If none of them makes sense, the message
  says what is wrong with it.
- Rips were very slow with a drive that reads the Q subchannel very slowly,
  such as the Plextor PX-708A, and the drive kept speeding up and slowing
  down. On such a drive, each track's first read now takes no Q, and 1 second
  of Q from the end of the track gives its control bits and shows any index
  point.
- Test Drive in Settings › Drives also works with a disc that could not be
  read, and the drive report then has the drive's table of contents.
- A drive switched on or plugged in while Silverside was in front, with no
  disc in it, did not show until you switched to another app and back, or put
  a disc in. It now shows at once.

## 0.9.9 (2026-11-19)

### Added

- **Add to Music** in the Disc menu adds an earlier rip's album to Apple's
  Music app at any time, and when "Add each disc to Music" is on in Settings,
  the toolbar has the button too. If Music seems to have the album already,
  Silverside asks first.
- An earlier rip of a disc of a set shows the disc's own title in a box set of
  multiple albums or titles, and so does a disc in a drive.
- Use Each Disc's Sleeve now also works for a box set whose images in the
  Cover Art Archive don't name a disc, when there is one front for each disc in
  the discs' order. The picker marks each front with its disc, so you can
  check them first.
- The report of a copy-protected disc, such as one with Cactus Data Shield,
  explains the C2 errors that come about every 6 seconds in every track: the
  drive fills in audio that the protection took out, so they are not damage.
- Search MusicBrainz… takes a link to a release in MusicBrainz, or its ID, for
  a disc that the lookup did not find: paste it in the search field. A link to
  a release group lists its releases. The "Not in MusicBrainz" chip opens
  the search too.
- The chip that adds a disc ID to a release found by its track lengths, its
  barcode, or a search opens MusicBrainz at that release, with its discs to
  choose from, not at a search for it.
- More Results, under Search MusicBrainz…'s results, shows the next 25
  releases that MusicBrainz found, up to 100.
- Help › Support Silverside, and Leave a Tip in the About window, open the
  page where you can leave a tip. Silverside stays free.
- The About window names Silvercode Studio, which makes Silverside, with a
  link to its website.

### Changed

- FLAC albums can now go into Music too. Music cannot play FLAC, so it gets
  Apple Lossless or AAC copies, made in their own folder (Settings › General ›
  Apple Music), never in the library and never over a file. When Music copies
  files into its own folder, as it does at first, Silverside deletes its copies.
- An album that Music has already is not added again after a rip or Encode.
- The Rip button has a new icon: a drive's pickup over the disc. During a rip,
  the level bars hang below the pickup and its laser's spot pulses on the
  disc.

### Fixed

- Search MusicBrainz… looked for your words in album titles only, so an
  artist's name did not help, and a release with a common title, such as
  *Valhalla*, could be missing from the results. Now it looks for them in the
  artists too, as MusicBrainz's own search does, and a catalog number, such
  as CK 67862, finds its release. So does `silverside album --search`.
- A rip just after you added the disc ID in MusicBrainz could still say
  "nearly the same TOC", until Look Up Metadata: the release's details came
  from Silverside's cache, from before the disc ID. A release whose details
  lack a disc ID that MusicBrainz now lists is looked up again.
- On an earlier rip of a set's disc, the Cover Art Archive picker said that
  the image you choose goes on every disc. It now says that Silverside asks
  next whether the image is for that disc only or for every disc, as it
  always did.
- A name edit, Update the Library, a new cover, Change Release, or a set's
  album gain wrote every tag of a FLAC, Apple Lossless, or AAC file again, so
  tags that another program had added were lost, such as a genre typed in a
  tag editor. Those tags now stay. MP3, AIFF, and WAV files keep only
  Silverside's tags.
- `silverside tags --json` printed a note before the JSON for a folder of
  album folders ("add --recursive"), and `silverside cdtext --json` printed
  one in place of it for a disc without CD-Text, so programs could not read
  the output. The notes now go to standard error.

## 0.9.8 (2026-11-16)

### Added

- The `silverside` command line tool has two new commands for albums that
  Silverside did not rip: `tags` shows an album folder's tags and covers, and
  `album` gives it the tags and cover art of its MusicBrainz release. For
  more, see Help › Command Line Tool, or
  [docs/cli.md](https://github.com/SilvercodeStudio/Silverside/blob/main/docs/cli.md).

### Changed

- A DTS-CD's album that keeps the stream is now named for it, such as
  "Forever Yours (DTS 5.1)", and the decoded copy beside it "Forever Yours
  (5.1)": the stream plays as static without a DTS decoder, so it is the one
  that needs the label. The decoded album alone keeps the album's own title.
  Albums encoded before keep their names.
- The welcome window and Help now advise System Settings › CDs & DVDs ›
  Ignore, so that Music does not open when a disc goes in. Music's Show CD
  setting is still there for people who want Music to open.
- Building from source: `make install-cli-local` installs the command in
  `~/.local`, and `make install` is gone. `make` now stops when it runs as
  root: `sudo make install` left build files that only root could replace, and
  the next build failed. The app's Install Command Line Tool… puts the command
  in `/usr/local`.

### Fixed

- A rip slowed to a crawl, or stopped, while the display slept, until the Mac
  was woken. While a rip, an encoding, or a repair runs, the Mac now stays
  awake and the display can sleep. The command line tool does the same.
- A drive that AccurateRip's list of drives does not have, such as Apple's USB
  SuperDrive, no longer stops the rip and asks for its read offset. The rip
  finds the offset from the disc's tracks in AccurateRip, and rips of later
  discs confirm it. Settings › Drives says when rips confirm an offset other
  than one set by hand.
- A rip that fails before it reads, such as for a drive whose offset is not
  known, now shows the whole message above the tracks, with a button to the
  drive's settings where it helps. Before, the status bar cut it to one line.
- Saving a release's artwork no longer fails on an image that the Cover Art
  Archive keeps as a PDF or GIF, such as a booklet: it is saved as it is.

## 0.9.7 (2026-11-15)

First public release.

### Added

- The `silverside` command-line tool comes inside the app. Silverside ›
  Install Command Line Tool… (or Settings › General) links it into
  `/usr/local/bin` or `~/.local/bin`, with its zsh, bash, and fish
  completions, so each update of the app updates the command too.

### Changed

- Silverside downloads as a disk image: open it, and drag Silverside to the
  Applications folder.

### Fixed

- On a copy-protected disc with a short audio track after its data track, the
  last track before the data took in the gap between the disc's sessions:
  minutes of noise and unreadable sectors, so it was never verified. It now
  ends with its music, and the release in MusicBrainz can fit the disc.
- A library on a NAS that was not yet connected when Silverside opened made
  its rips look moved or deleted, and they stayed so. Such rips now show as
  offline and keep their place in Recent Rips, and Silverside looks again when
  a disk or network share is connected or disconnected.
- Rip History could show one rip twice, and leave out another, when a disc
  was ripped again into the same folder; opening the earlier rip showed the
  later one. Each rip now has a row of its own and opens as itself, marked
  "Replaced" when a later rip of the disc took its place.
- The video of a CD+G disc's graphics stayed in the rip's folder when the rip
  was not verified and was accepted and encoded later. It now moves into the
  album folder with the music, as a verified rip's video does.
- A CD+EG disc that sends its display settings split over two symbols, as
  *Divacore* does, showed only its first picture in 256 colors: the pictures
  after it never drew. Its video now shows every picture.

## 0.9.6 (2026-11-11)

### Added

- A disc of a set can have a cover of its own, such as each volume's cover in
  a box set: a cover chosen on one disc asks whether it is for that disc only
  or for every disc. That disc's files embed its own cover in place of the
  set's, and Use the Set's Cover takes it away. A new cover for the whole set
  asks whether the discs with their own keep them.
- Dynamic range, measured with ReplayGain: each track's and each disc's DR, as
  the DR meter and the Dynamic Range Database have it, and their loudness range
  (LRA, EBU Tech 3342). The rip report lists them, with the whole set's for a
  set, and the files get them as tags: DYNAMIC RANGE and ALBUM DYNAMIC RANGE
  (the disc's), and REPLAYGAIN_TRACK_RANGE and REPLAYGAIN_ALBUM_RANGE.
- Help › Report a Problem… opens a new issue on GitHub in your browser, with
  Silverside's version, your Mac, and your drives filled in, and Help › Send
  Feedback… opens a new discussion there, for comments and ideas. Nothing is
  sent until you submit it. The help now lists every file Silverside keeps,
  and how to remove it.
- VoiceOver names the app's own controls and pictures: the Rip button and
  its progress, each track in the disc graph, the name fields, the track
  table's checkboxes and results, the covers, the chips, and the player. The
  pictures in the cover and release pickers are buttons, so the keyboard
  reaches them too.
- Silverside updates itself: once a day, if you agree at its second launch
  (Settings › General changes it), it asks silverside.app for a new version,
  and Silverside › Check for Updates… asks at once. An update that arrives
  during a rip or other work waits for the work to end. A copy built from the
  source code does not check.

### Changed

- The library can move, to a NAS for example: copy it, then choose the new
  place in Settings › General. A report in an album folder finds its album
  where it is now, and a rip's report keeps its album's place relative to the
  library, not as a full path.
- Earlier rips show at once when the app opens, and a library on a NAS opens
  much faster. Silverside keeps a copy of each album's report on the Mac, and
  reads a report from the library again only when it changed.
- The folder at the bottom of the sidebar is now the music library when rips
  are encoded. Hold Option to see the rips folder there instead.
- A disc that CTDB has and AccurateRip does not rips in about half the time.
  Each track is checked against CTDB's checksum of the track as soon as it is
  read, so a track that matches needs no second read, as with AccurateRip,
  and shows as verified at once. A rip of some tracks only is checked this
  way too.
- A repaired track's line in the track table says "samples repaired", so it
  does not read as more sectors than were re-read.

### Fixed

- A disc that MusicBrainz does not have could be named after another release
  whose track lengths nearly fit, with no way back: its IDs, label, genre,
  and cover stayed, and so did the names you typed, for that release.
  None of These in the release picker, and No Release in Change Release…,
  now make it a disc of its own that keeps the names you see and your cover.
  The disc then counts as not in MusicBrainz, in a drive and in a rip.
- A track whose loud parts were clipped could be taken for a DTS stream after
  its rip (*Remember* on John Lennon's *Anthology*), and then its encoding
  failed. Clipped samples can look like DTS sync words, but too close
  together to be DTS frames, which are now required.
- An album name taken back to MusicBrainz's on one rip of a disc could
  come back as the name kept before it, once 8 later rips of the same disc
  were given names.

## 0.9.5 (2026-11-07)

### Added

- A rip of a disc with CD+G graphics saves each track's graphics as
  `Track 01.cdg` and so on, the file that karaoke players and VLC read, in a
  drive that gives the subchannel (not the HL-DT-ST BU50N). Each pack of the
  graphics carries its own error correction, which the rip applies, and a
  pack damaged past it, or with a correction that a second read must
  confirm, is read again. The report has a table of the graphics,
  and `silverside rip` now looks for them too.
- `silverside video` makes a video of a CD+G disc's rip: the graphics as a
  CD+G player draws them, over the audio exactly as ripped (Apple Lossless),
  the whole disc in one `.m4v` file with a chapter for each track, named by
  its title. It plays in QuickTime Player, the TV app, VLC, and others.
  Its audio is Apple Lossless, exactly as ripped, or AAC (`--audio aac`) for
  a smaller file. It goes into the album's folder, named after the album.
- The app asks, as a rip of a disc with CD+G graphics starts, whether to make
  that video after the rip, and with which audio (Settings › Ripping keeps an
  answer; `silverside rip --video`). An earlier rip's toolbar has Make Video.
- Videos of CD+EG discs (CD+Extended Graphics, from a few Japanese releases)
  in their 256 colors, with their dissolves between pictures, as a CD+EG
  player such as a Sega Saturn shows them; or in 16 colors, as a CD+G player
  shows the same disc; or both, to compare (`silverside video --picture`).
- The encoding puts each track's CD+G graphics beside its file in the album's
  folder, with the same name (`01 Song.cdg` beside `01 Song.flac`), as
  karaoke programs and VLC pair them.
- An earlier rip or a set shows its other artwork (the back, the booklet,
  and so on, in the Artwork folder) after the cover in Quick Look, and how
  many images there are in the cover's corner, such as "+6".

### Changed

- A secure rip stops re-reading a damaged track's suspect sectors when the
  CTDB repair after the rip can correct all of them, instead of reading
  them for up to 16 rounds. It does this only when an earlier track of the
  disc matches a CTDB entry with repair data. If the repair still cannot
  correct them, it reads those sectors again itself.
- The track tables give the Status, AccurateRip, CTDB, and Encoding columns
  more room in a wide window, and the title the rest. Before, these columns
  could come back squeezed to their smallest widths each time the disc's
  view showed again. A column dragged wider keeps its width while the view
  shows.
- About › Acknowledgments names Exact Audio Copy, XLD, and cyanrip, the
  rippers that inspired Silverside, in one line at the end, after the
  services and programs that Silverside uses. It also thanks Adélaïde Casa
  and Adam Gashlin, whose pages made CD+EG's graphics public.
- A set's discs that MusicBrainz gives no title show their track count in
  grey italics, so it does not read as a name.
- When every read of the tracks that do not verify agrees, with no errors
  from the drive, the advice no longer asks for a rip in another drive: the
  disc itself holds that audio. For a CD-R, a rip of a pressed copy is the
  way to verified audio.

### Fixed

- A rip stopped part way, in a folder that held a finished rip of the
  disc, replaced some of that rip's tracks but left its report, so an
  encoding of it stopped with "no longer decodes to the audio that was
  ripped and verified". Now the earlier rip stays as it was until the new
  rip has read every track.
- A track that Repair read again with the disc in a drive could lose its
  place on the disc and give other audio for most of its length. The repair
  took it as a real version, so nearly every sample became suspect, no
  repair of the disc could succeed, and the suspects file grew to hundreds
  of megabytes. Such a read is now left out and read again, and one kept
  from before is left out of the pool, with its suspects. Which reads lost
  their place is decided by AccurateRip, or else by the reads that agree,
  so good reads win over a rip's own copy that lost its place.
- A second rip of a disc given another album name (to keep a version with
  pre-emphasis beside a de-emphasized one, say) gave the first rip that name
  too, and a later change to the first rip would have renamed its files. A
  name changed on one rip now reaches the rips of the release's other discs,
  but not the other rips of the same disc, and a rip named before keeps
  its name.
- Notes on an older rip whose folder a later rip of the disc took went into
  the later rip's report. They now stay with the older rip, in Rip History.
- A release found by Search MusicBrainz… whose lengths MusicBrainz lacks in
  part could be checked against one of its discs and named as another.
- Look Up Metadata on a rip encoded with the command-line tool lost its
  album when MusicBrainz had changed the album's title: Update the Library
  then found no files.
- A change to your own set that failed (a file in the way, for one) still
  changed the set, so the disc went in as the wrong set's the next time. A
  disc put in another's place now goes in only when that disc's rips have
  left the set.
- A disc in a drive that left your set lost the date and the cover it had
  there, and the track titles typed for it.
- A rip of one edition of an album went into the album folder of another
  edition with the same name, with no question when no file names were the
  same: their files and reports mixed there, the first edition's cover
  stayed, and players listed them as one album. The rip now asks for a name
  of its own, such as "Bitches Brew [2015]", or puts it in the same folder
  when you say so. The command-line tool stops instead, unless given
  `--overwrite`.
- The Cover Art Archive picker grew wider than its window for a release with
  several labels, cutting off its left side.
- Renaming a set's album renamed its folder with the first disc, and the
  other discs then failed: their reports had moved with the folder.
- A set's album name typed without pressing Return was not kept, though it
  still showed, so Update the Library wrote the old name. A name is now kept
  when you leave the field, and before Update the Library or Encode Discs.
- A set whose album you renamed kept its old name in the sidebar, the sets'
  table, and the window's title.
- A name with a period at its end lost it inside file and folder names too:
  "05 V.I.P - SAY YES" for the artist V.I.P., and "R.E.M - Murmur" for a
  folder named by artist and album. Only the very end of a file or folder
  name loses its periods now, as some file systems need. Update the Library
  renames such files.

## 0.9.4 (2026-11-04)

### Added

- The CD+EG logo (CD+Extended Graphics, CD+G's successor from a few
  Japanese releases), for a disc whose subchannel has its graphics. In a
  drive that gives the subchannel, a CD+G disc gets a second of each
  track looked at, since CD+EG graphics can be in later tracks only.
  `silverside info` says "CD+G and CD+EG graphics".
- The CD-RW logo (Compact Disc ReWritable), for a CD-RW with music on it,
  and on the drive's page for a blank CD-RW. Before, such a disc got the
  plain Compact Disc logo.
- A blank CD-R or CD-RW is named as one: the drive's page says "This is a
  blank CD-R" with the CD-R or CD-RW logo, the sidebar says "Blank CD-R", and
  `silverside drives` says "a blank CD-R"; `info`, `rip`, and the other
  commands say the disc is blank. Before, it was a disc whose TOC could
  not be read.
- Your own sets, for the discs of a box that MusicBrainz does not know: Part
  of a Set… puts a disc in one, with the set's title, artist, and number of
  discs, and the discs become one album, as a MusicBrainz set's do. When
  CD-Text's album title gives the disc's number ("Seven Classic LPs [Disc 2]"),
  the set and the number are filled in, and the next disc of the box offers
  to join the set at once. An earlier rip can join a set too, and so can a
  disc that MusicBrainz has, from Disc › Put in Custom Set…: a disc in your
  set is named as the set's, whatever MusicBrainz finds for it. A disc that
  leaves your set, or whose place in it another disc takes, keeps the names
  it had there.
- Search MusicBrainz…, for a disc whose ID MusicBrainz does not know, or
  whose release it got wrong: on the disc's page, in Disc, in the release
  picker, and in Change Release…. Search by names, barcode, or catalog
  number; each release shows its cover, what tells editions apart, and
  whether one of its discs has as many tracks as yours. The release you
  choose must have a disc whose track lengths fit yours, each within a few
  seconds, so another recording of the same works does not pass for it.
- Change Release… (and its search) can keep your track titles: each track
  keeps the title it has now, and the album's names, the date, the
  composers, and the MusicBrainz IDs become the new release's. A disc of
  your own set that moves to a MusicBrainz release leaves the set.
- Notes on a rip: Edit Notes… (in Rip History's and Recent Rips' menus, and
  in Disc) keeps your own text with the rip, such as "stealth HDCD, no logo".
  Rip History has a Notes column and searches them, the rip's page shows
  them, and the report has them. They stay when the rip's files move or go.
- Look Up Metadata (⌘L) works on an earlier rip too: it asks MusicBrainz for
  the rip's release again, for a disc ID you added there since or names that
  changed, and every rip of the release follows, so a set's discs lose
  "nearly the same TOC" at once. New names go into the files; a disc ID
  alone changes none. Change Release… asks MusicBrainz afresh as well.
- A disc that MusicBrainz does not know by its ID is looked for by its
  barcode (its MCN, when the disc has one), and a release with a disc whose
  tracks fit is used, as a match by the track lengths is.

### Changed

- A hidden track before track 1 shows in the track table, as track 0, with
  its name from MusicBrainz: on the drive's page before and during a rip,
  and in an earlier rip. Its status says whether the reads agree, since
  AccurateRip and CTDB do not cover it, the status bar says "and the
  hidden track" before a rip, and a chip in the result says the disc has
  one. Before, the track was ripped and encoded, but only the log and the
  report said so.
- Rips are almost twice as fast in drives that read at half speed when they
  read the Q subchannel too (the HL-DT-ST GUC0N and PLDS DS8A5SH). Silverside
  times this at a drive's first rip. Such a drive reads the Q subchannel in
  one stretch of each track in six, which is enough for the track's flags
  and index points, and reads all of it only for a track where an index
  point shows.
- A drive that flags C2 errors in nearly every sector of a track no longer
  makes a secure rip read the whole track again, sector by sector. Such
  flags say nothing about where errors are, so they are not used for that
  track, and the log and the report say so. The disc graph no longer fills
  the track with "Flagged by the drive".
- The sidebar lists the 8 sets with the newest rips, not every set, and All
  Sets (in the sidebar and the View menu) shows every set in a table to
  search and sort. A set opens its page, and its discs their results.
- Find (⌘F) puts the insertion point in the search field of Rip History, or
  of All Sets when that shows. Typing there no longer slows down: the table
  is searched when you stop typing. A search ignores case, accents, and
  curly quotes and dashes, so "dick's" finds Dick’s Picks. Back from a rip
  or a set finds the table with its search, order, and selection as they
  were.
- A track being re-read shows the sectors and the round on two lines, so
  the round is not cut off.

### Fixed

- MP3 files show their year in the Finder and other Apple software. Apple
  reads the year only from an older tag frame (TYER), so Silverside now
  writes it there too. A date such as "1962-1964", which the MP3 date frame
  cannot hold, gives its first year there. Update the Library adds it to MP3s
  encoded before.
- CD-Text titles that start with their track's number ("01 St. Louis Blues")
  lose the number, when every titled track has its own.
- The track table's columns can be resized during a rip. Before, the table
  was drawn again at every step of a read, and a drag did not hold.
- "100 matchs" in Rip History's search is "100 matches".
- The mouse's back and forward buttons go back and forward in the main window,
  as they do in the Help window.
- In some drives (the PLDS DS8A5SH and the HL-DT-ST GUC0N), every
  sector showed C2 errors, and the rip had none of the disc's Q subchannel
  (pre-emphasis marked there only, index points). These drives return the
  two in the other order. The audio was not affected.
- In some drives (the MATSHITA UJ260AF), a CD+G disc did not get its logo:
  the drive gave the wrong subchannel for audio it had just read. The look
  before a rip now reads the subchannel first.

## 0.9.3 (2026-11-01)

### Added

- A release with no images in the Cover Art Archive takes another release
  of the album's, as the archive chooses it: the cover and, if you keep
  all artwork, every other image. A chip says "Another release's cover",
  and the badge on the cover counts that release's images and opens them.
- Other Releases' Cover Art… in the cover's menu shows the images of the
  album's other releases. Choose one's main front to make all of its
  images this release's artwork, or any other image as your cover.
- An earlier rip or a set can get its artwork after the fact: after you
  choose another release's cover, Silverside offers to save that release's
  other images too, and Download Artwork… in the cover's menu fills the
  Artwork folders of the rips and the album. The old images stay until the
  new ones are all downloaded.

### Changed

- The command-line tool takes a drive's short name with `-d`, as
  `-d asus` or `-d bu50n`, besides the disc's BSD name. `silverside drives`
  shows each drive's name, and sets the BSD name apart from the album. A
  read offset can be set for a drive with no disc in it.
- `silverside eject -d <drive>` ejects a disc that macOS never recognized,
  which has no BSD name, and opens an empty drive's tray. `silverside
  drives` says when a drive holds such a disc.
- `silverside eject --all` ejects DVDs and Blu-ray discs too, not only CDs,
  and goes on to the other drives when one refuses.
- About › Acknowledgments › License and `silverside license` show the
  copyright notice and the full text of the license, the GNU General
  Public License, version 3 or later. Contributions come in under the
  terms in CONTRIBUTING.md.
- Silverside is for archival copies of discs that you own, for your
  personal use. The welcome asks you to agree to this, and Settings ›
  General keeps the agreement; the app does not rip a disc without it, and
  asks at the next rip. `silverside rip` asks once at a terminal, and
  `silverside --accept-disclaimer` agrees ahead of time.
- An earlier rip of one disc of a set names the other discs only, as
  "Disc 2 of 2 · disc 1 still to do", not "Disc 2 of 2" twice.
- The welcome no longer offers WAV files only, so that it fits a 13-inch
  screen with the new agreement. Settings › General still turns encoding
  off.
- The longer help pages (Ripping a Disc, Verification, Troubleshooting)
  start with a list of their sections, and the pages link to each other
  where one refers to another. The Help window has Back and Forward: in
  its toolbar, with ⌘[ and ⌘], with a mouse's back and forward buttons,
  and with a swipe on the trackpad.
- The About window shows the version once, as "0.9.3", not "0.9.3 (1)":
  the app's build number is now its version.
- A set of two discs says "both discs", not "all 2 discs", and a disc of
  two tracks "both tracks".
- A repaired track's line in the Status column is shorter, so it fits:
  "116 sectors re-read · 3,356 repaired".

### Fixed

- After CTDB's repair data was tried and the errors were too many, the
  advice said that the matching entries had no repair data. It now says
  the errors were too many.
- A damaged track could be called accurate when it was not. Where reads
  of a sector disagree, a secure rip tries thousands of combinations of
  them against AccurateRip, and one of them could match a checksum that
  only a few rips have, by chance. Now such a match counts only when both
  of AccurateRip's checksums agree, or it has the most submissions for the
  track. A rip also keeps an earlier rip's track only by the same rule.
- The drive test's speed check could give a speed far too low when the
  drive had spun down: the time to spin up counted as reading. It now
  reads once before it starts the clock.

## 0.9.2 (2026-10-30)

### Added

- A rip keeps what an earlier rip got right. When a rip is stopped, or a
  drive gives up on a damaged disc, the next rip of the disc, in any drive,
  keeps each track that AccurateRip says is accurate and reads only the
  rest; CTDB still checks the whole disc. A chip says how many tracks were
  ripped before, and those tracks show "From an earlier rip". Read every
  track again in the rip options (or `rip --read-all`) turns it off.
- An EAC-style log: beside each rip's report, `Rip Report.log` has the rip in
  the layout of Exact Audio Copy's logs, for people and tools that read those.
  Its CRC-32s and AccurateRip checksums are the same as EAC's for the same
  disc (checked on four discs). It names Silverside as the program that wrote
  it, and has no EAC log checksum. On by default; Settings › Ripping turns it
  off, as does `--no-eac-log`.
- Silent tracks: a disc with tracks of nothing but digital silence, such as
  the 91 one-second tracks before the hidden songs of Nine Inch Nails
  *Broken*, can leave them out of the album. Silverside rips and verifies
  every track, then asks before encoding: **Leave Out** writes no files for
  them, and the other tracks keep the disc's numbers (the hidden songs stay
  tracks 98 and 99); **Keep** encodes them as any track. A disc image keeps
  every track. The answer can be set in Settings › Encoding, and the command
  line has `--silent-tracks`.
- A Medium column in Rip History: what each disc is, as its logo says (CD,
  CD-Text, CD-R, Enhanced CD, HDCD, DTS, and so on). For HDCD it says what
  the codes ask for (peak extend, gain), or that the files hold the decode;
  for DTS, that the files hold the decode. Sort by it, or search for
  "HDCD" or "Enhanced", to find the rips of a kind.
- A Copy Control CD (a copy-protected disc, such as some EMI releases of
  2001 to 2004) shows the Copy Control logo, when MusicBrainz names the
  release's format so.

### Changed

- In the sidebar, a drive's disc takes the progress bar's colors while it
  rips, and turns while the drive reads: a rip, a repair's re-reads, a drive
  test, or a track that plays from the disc. With Reduce Motion on, it stays
  still.
- While a drive rips, the sidebar names its disc after the progress, as in
  "Ripping · 27% · Cornell 5/8/77", so busy drives can be told apart.
- Save Data Track… is in the Disc menu too, for the disc in the selected
  drive, and the disc's data track chip says "saved" once a rip has it.
  While it reads, the drive's status bar and its sidebar row show how far.
- `silverside drives` says on each drive's first line what disc it holds,
  with the device name for `-d`, or "no disc", and leaves a blank line
  between drives.
- When the MusicBrainz lookup of a new disc fails, Silverside tries once
  more after 5 seconds. If that fails too, point to the "lookup failed" chip
  to see why, and click it to look up again.
- In a box set's Cover Art Archive images, the main front comes first, then
  the images for the disc in the drive, which also load first.
- When the Cover Art Archive cannot send a release's images, its picker says
  so in plain words, with what to do, and an image whose thumbnail did not
  come shows a mark in place of a spinner that never stops.
- The disc's logo beside the Rip button sits on glass, as on an earlier rip,
  so that the tracks under it do not show through.
- Tracks that AccurateRip has no checksum for because they are silence are
  named so: "91 silent tracks (no AccurateRip checksum)".

### Fixed

- A short gap of tape hiss before track 1 (less than a second, and quieter
  than about -40 dBFS) was kept as a hidden track. It is now left out, as a
  CD player skips it; a hidden song is longer, or clearly audible.
- A cover you gave a disc was lost when its rip was stopped and the disc went
  in again. It is now kept for the release as soon as you give it.
- A rip got no cover when the Cover Art Archive's list of a release's images
  could not be read. Now it gets the front cover, which Silverside showed as
  the disc was read.
- A disc whose cover failed to download as it went in kept showing no cover,
  even after choosing the main front in Cover Art Archive…. The download is
  now tried once more after a few seconds, and choosing the main front gets
  it again.
- While a track played from an earlier rip, the player bar covered the
  disc's logo at the table's corner. The bar now sits below the window's
  content.

## 0.9.1 (2026-10-29)

### Added

- A disc's logo beside the Rip button: Compact Disc, or what the disc is
  besides (CD-Text, CD-R, Enhanced CD, CD+G, Super Audio CD, HDCD, DTS).
  As a disc is read, Silverside listens to a few seconds of its first
  tracks for HDCD codes and a DTS stream, and, in drives that give it, looks
  for CD+G graphics, so the logo is right before you rip. An earlier rip
  shows its disc's logo too, at the track table's lower left, on glass so
  that the tracks that scroll under it do not show through.
- The HDCD chip shows before a rip too, with what the codes in the first
  tracks ask for (peak extend, gain), from the same few seconds.
- A DVD, DVD-Audio, Blu-ray, or Ultra HD Blu-ray disc in a drive is named,
  with its logo, in place of "Insert an audio CD", and Eject works for it.
  `silverside drives` names it too.
- **Change Release…** for an earlier rip: choose another release of the disc
  in MusicBrainz, such as your edition, or one added since the rip. The
  rip's encoded files get the release's tags, names, and cover, with no new
  rip.
- **DTS-CDs.** A rip finds the DTS stream (surround sound that plays as
  static without a DTS decoder) and asks what to encode: the album as the
  disc has it with a decoded copy beside it, such as "Forever Yours (DTS
  5.1)", the decode alone, or the stream alone. Decoding needs ffmpeg
  (`brew install ffmpeg`), which Silverside runs as a separate program, as
  it runs lame. The decoded files have every channel (FLAC or Apple
  Lossless at the stream's 20 or 24 bits, AAC, or AIFF), are gapless across
  the tracks, and have ReplayGain; they are tagged DTS=decoded. Decode DTS…
  decodes an earlier rip, the preview plays a DTS track decoded (mixed to
  stereo), and Settings › Encoding has the choice. `silverside rip` and
  `encode` take `--dts`.

### Changed

- "Various Artists" is recognized as typed in other ways too ("various
  artists", "Various Artist", "Various"; not "VA"), and spelled as
  MusicBrainz has it. The Album Artist field then says Compilation, and
  every track shows its artist field to fill in.
- The AccurateRip chip no longer says "other pressing": tracks that match
  another pressing count with the accurate ones, and the tooltip says which.

### Fixed

- On a Mixed Mode CD, whose first track is data (Sarah McLachlan, *The
  Freedom Sessions*), every song had the name of the track before it, and
  track 2 was "[data track]". Now the data track is left out of the names,
  and the songs are numbered from 1, as MusicBrainz numbers them. Add to
  MusicBrainz lists the data track first, as MusicBrainz needs it.
- A rip that no database verifies, such as one of a disc that AccurateRip
  and CTDB do not have, said "Failed" and "rip failed" when it was not
  encoded, and named only track 1. Now the rip counts as done, and Encode…
  in the banner accepts it as it is and encodes it. It no longer asks about
  HDCD, pre-emphasis, or DTS first, for an encoding that does not happen.
- A DTS decode in quad (front and surround pairs) could not be encoded in
  FLAC or Apple Lossless, as the check after encoding failed, and in AAC its
  surrounds were lost or moved to the center. Now each speaker's audio
  stays in its own channel in every format, checked with ffmpeg's decode as
  well; where a format has no layout of just those speakers, silent channels
  fill it out (quad in Apple Lossless is 5.0 with a silent center).
- Playing a DTS track that starts with a few seconds of silence played the
  stream as static, from a rip's file or from the disc. Now Silverside waits
  for a second of sound before it decides, and an earlier rip's tracks play
  as the rip found them.
- Encoding an earlier rip of a DTS-CD with Add to Music added the stream to
  Music, where it plays as static. Now Music gets the decoded copy, as after
  a rip, or nothing if there is none.
- The genre was "Non-Music" when that had the most votes in MusicBrainz, as
  for *The Traveling Wilburys Collection*. Now it is the music's genre with
  the most votes, and "Non-Music" only where it is the one genre.
- A label that MusicBrainz lists twice, with two catalog numbers, was in the
  Label tag twice. Now each label and each catalog number is there once.
- On a disc that MusicBrainz does not know, a track with no artist of its
  own was tagged "Unknown Artist" after you typed the album artist. Now it
  takes the album artist.
- Typing a name was slow, and could drop a key, more so on a disc with many
  tracks: each key redrew the whole page. Now the rest of the page changes
  when you accept the name (Return, Tab, or clicking elsewhere), and a rip
  started while you type still gets the name.
- Tab in a track's title or artist went to the sidebar. Now Tab and
  Shift-Tab go to the next and previous track's fields, before a rip and in
  an earlier rip. In an earlier rip, the track names stay open to typing
  while the encoded files take the names before them.
- A disc that MusicBrainz does not know could get the names of an unrelated
  album with as many tracks and about the same length, such as another
  20-track compilation. Now a release that MusicBrainz finds this way is
  offered only if each of its tracks is within 3 seconds of the disc's;
  else the disc counts as not in MusicBrainz.
- Stop during the CTDB check could still lose the rip when it came while CTDB's
  repair data was downloading. Now the rip is kept then too.
- **Save Data Track…** replaced a data track image, and the folder of its
  files, that the rip had not put in the album folder, such as another
  edition's or files of your own. Now it asks first, and `Data track` files
  that the rip put there are replaced as before.
- An Enhanced CD whose Mac partition map uses 2048-byte blocks had the end of
  its Mac partition left out of the data track's image, as zeros. Now the map's
  block size is used, and when the map's end is not certain, the whole track is
  read.
- A change to the report of a rip from Silverside's archive format (the report
  inside a larger file) went beside that report instead of into it, so Save
  Data Track could leave the album folder without the data track.

## 0.9 (2026-10-28)

### Added

- **Index points:** some discs, most often classical ones, mark parts of a
  track with index 02, 03, and so on. A rip finds them in the subchannel it
  already reads with the audio, and the CUE sheet, the report, and the log
  have them, so the disc can be burned again with them.
- A pregap that cannot be found, because the subchannel near the track's
  start cannot be read (a scratch can do that), shows as "unknown" in the
  report and the log, instead of as no pregap.
- An earlier rip's album, album artist, and date can be edited in its
  header, as its track titles already could. Press Return or leave the field
  to keep a change: the files take the new names then, not while a name is
  half typed (track titles too). The names are kept for the release, and the
  sidebar, Rip History, and the report pane show them. A set's are still
  edited in the set's view. When two editions were encoded into one album
  folder, renaming one moves only its own files, and the other keeps its
  folder, report, and CUE sheet; a file that both list is copied.
- **Save Data Track…** on an earlier rip reads its Enhanced CD data track from
  the disc in a drive, when the rip did not save it: it failed, or the rip left
  it out. It goes into the rip's folder, and into the album folder with its
  files if the rip was encoded.
- **Accept a rip as-is:** an earlier rip that is not verified can be
  encoded with Encode…, after you accept it. It goes into the library as a
  verified rip does, and its report and an "Accepted as-is" chip say which
  tracks are not verified.
- A disc you ripped before shows a "Previously ripped" chip in its header, which
  says whether that rip is verified and opens it when clicked.
- **Move to Trash…** for an earlier rip, from its menu in Recent Rips and Rip
  History: the rip's folder with its WAV files, or for a rip in the library, its
  report, encoded files, CUE sheet, and disc image. Files that another rip in
  the same album folder uses stay.
- **New Release in MusicBrainz** (Disc menu, and the release picker): for a
  disc that MusicBrainz has only as part of another release, such as the
  single-disc edition of a set's first disc. It opens MusicBrainz's release
  editor with a new release copied from that one (release group, names,
  recordings, labels) and this disc's track lengths and disc ID, but not the
  other edition's barcode or catalog numbers.
- **Add to MusicBrainz:** a disc that MusicBrainz does not know has an "Add to
  MusicBrainz…" chip, before the rip and on the earlier rip. It opens
  MusicBrainz's release editor in the browser with the names you typed, the
  track lengths, and the disc's TOC filled in, so the disc ID is attached when
  you submit the release. When MusicBrainz has the release but not the disc
  ID, an "Add Disc ID…" chip beside it opens the page that adds the disc ID to
  the release you find.
- **Enhanced CDs:** the data track after the music, with extras for a computer,
  is saved as an ISO disc image and copied into the album folder as
  `Data track.iso`, with its files copied out beside it into a `Data track`
  folder, where the pictures, videos, and pages open as they are. The image
  holds the track exactly; its file system counts from the start of the disc,
  so it does not open by itself, and the report says where it starts. The
  first rip of such a disc asks whether to save it, with "use this answer for
  every disc" (Settings › Ripping, `dataTracks`, or `rip --data-tracks`). A
  chip in the header shows a disc with a data track. The data track is read
  after the music's rip is complete, with its own progress, so a data track
  that fails costs nothing of the music: the report says it was not saved, and
  why. It is read only to the end of its file systems, because the empty
  sectors after them can be unreadable (one drive stopped answering there),
  and the image has zeros there, as when a drive reads them. A drive that
  cannot read the track gives up after 200 sectors in a row fail.
- When MusicBrainz has a disc's ID on another release only, but a release you
  ripped other discs of has a disc with the same track lengths, a chip asks
  "Disc 2 of your 4-disc Vegas 96?". A click opens MusicBrainz's page that adds
  the disc ID to that release. This finds a set's other edition, and a disc ID
  that someone added to the wrong release.
- On an Enhanced CD, a drive that can read past the end of the music (the
  MATSHITA can) reads the last track to its end, instead of leaving its last
  few samples silent.
- The report says when the first or last few samples of the disc's audio are
  silence because the drive cannot read past its edge. With the read offset,
  those samples come from past the edge; AccurateRip and CTDB do not check them.
- **The rip history keeps every rip**, in a folder of its own beside the
  settings, so a rip stays in Rip History after its album is moved out of the
  library (to a NAS) or deleted, marked "Moved or deleted", with its report and
  graph. Look for Moved Rips… finds the albums in a folder you choose; Remove
  from History forgets one. The About window's counts include them. The rips
  you have now go into it the first time the app looks through your folders.
- `silverside drives` names the disc in each drive when MusicBrainz knew it at
  an earlier lookup, from the cache, so it waits for no request.

### Changed

- During a rip, the status bar shows the time since the rip started, and it
  keeps counting through the re-reads and the CTDB check, when nothing else
  moves. A CTDB repair that re-reads damaged sectors says so, round by round.
- A rip's CTDB repair no longer reads again the sectors that the rip's own
  re-reads already read in the same drive, which took minutes on a damaged disc
  and gave nothing new. Repair, best in another drive, still re-reads them.
- A disc that MusicBrainz does not know gets the names and the cover of your
  newest rip of it that has names, so a second rip, in another drive or after a
  cleaning, does not need them typed again.
- The "Disc N of your release?" chip names each edition by its catalog number,
  so two editions with one title can be told apart.
- The track table is quieter. Green marks only each track's result; AccurateRip
  and CTDB show their match as a check mark and the number of rips that agree.
  The Repaired column is gone, and Re-reads is hidden at first: a short line
  under the track's result says how many sectors were re-read and how many
  samples CTDB repaired. Control-click the column headings to show the
  Re-reads column again, or to hide AccurateRip, CTDB, or Encoding; the table
  keeps your choice.
- An earlier rip's report pane is hidden at first, and stays shown or hidden as
  you leave it.
- Track and disc info is shorter: a file's tags and the disc's IDs fold away
  under their headings, and a long list scrolls.
- Settings › Encoding shows the options of the chosen format only, at the top.
- While a track is read again, the sidebar says "Reading track 6 again"
  instead of a percent that stands at 100%, and it shows the encoding's own
  progress while the album is encoded.
- The AccurateRip chip counts tracks that match another pressing with the
  others: "AccurateRip 12 / 13 · other pressing", not "AccurateRip 0 / 13" and
  a second chip. A sector whose re-reads never agreed, on a rip that CTDB
  verified as it was, is "confirmed by CTDB", not "fixed".
- The "Disc ID match" chip names the release when you point to it (its media,
  such as CD + Blu-ray, label, country, and date), and a click opens the
  release in MusicBrainz. "Several releases match" opens the release picker.
  The picker names media other than plain CDs, and a release with a disc that
  is not a CD says so in its disc chip: "Disc 1 of 2 · CD + Blu-ray".
- `silverside metadata --cover` takes any image that macOS reads, such as WebP
  or HEIC, and makes it a JPEG, as the app does. JPEG and PNG stay as they
  are. In the app, Choose Cover offers only such images, and a file dropped on
  the cover that cannot be used, such as an SVG drawing, gets a message
  instead of no change.

### Fixed

- Stop during the CTDB check lost the rip: the tracks were read, but no report
  was written. Now the rip is kept, as not checked by CTDB, and Repair can
  check it later.
- Eject crashed the app when macOS refused to unmount the disc, as it can for
  an Enhanced CD whose data session is in use. Now it says why the disc could
  not be ejected.
- A repair that could fix only some tracks could change a track that
  AccurateRip had already matched, and make it wrong. With a CTDB entry from
  another pressing, the check of a track also covers the end of the track
  before it, and a correction there was kept without proof. Now a correction
  is kept only where a track check covers it, and a track that AccurateRip
  matches is never changed. The repair log says "7 entries", not "7 entrys".
- After an encode deletes a rip's WAV files, the rip's folder goes too. A cover
  or artwork that the rip found in its folder already, or that a later change
  of cover wrote there, stayed behind with the folder; now each such file goes
  when the album folder has the same file. Files of your own stay, and nothing
  goes when the album folder is the rip's folder or inside it.
- A track whose re-reads never agreed on a sector, on a rip that CTDB then
  verified as it was, stayed "not accurate" in AccurateRip, though its audio
  was right. It is now checked again, at another pressing's offset too, as a
  CD-R copy needs.
- The rips folder at the foot of the sidebar no longer overlaps the last item
  of a long list.
- A disc with no audio, such as a game or program CD, showed as "Audio CD ·
  0 tracks" with an empty track list. It now shows as a data disc, in the app
  and in `silverside drives`.
- Look Up Metadata asks MusicBrainz again. It used the answer kept from the
  last lookup, so a disc just added to MusicBrainz stayed "Not in
  MusicBrainz" for up to a day.

## 0.8 (2026-10-27)

### Added

- **De-emphasis:** a track mastered with pre-emphasis, a treble boost that a
  CD player takes out again, can now be encoded as a CD player plays it. The
  tracks become 20-bit FLAC or Apple Lossless files (24-bit AIFF and WAV),
  tagged DE_EMPHASIZED=yes, with ReplayGain measured on the result; the other
  tracks of the disc stay bit for bit as pressed. The app asks before it
  encodes such a disc and advises De-emphasize; Settings › Encoding can give
  one answer for every disc. Kept as pressed, the tracks are tagged
  PRE_EMPHASIS=yes. The tags are written in every format. The CUE sheet marks
  the tracks kept as pressed (`FLAGS PRE`), not the de-emphasized ones, so that
  a player does not take the boost out twice. `silverside` has
  `--pre-emphasis` and the `preEmphasis` setting. A disc image always keeps
  the disc as pressed, with its CUE sheet's marks.
- Pre-emphasis is found in the disc's subchannel as well as its table of
  contents. Some discs set it in one place only: the Denon Audio Technical CD
  marks 23 tracks in the subchannel and none in the table of contents. The
  rip reads the subchannel with the audio, at no cost in time on the drives
  tested. A rip with pre-emphasis shows a chip.
- The rip log and the report list each track's control bits: pre-emphasis,
  digital copy permitted, and four-channel audio, and say whether each came
  from the table of contents, the subchannel, or both. Four-channel audio is
  in early versions of the CD standard, but no released disc is known to use
  it (the 1999 edition gives the bit to broadcasting); a disc that
  sets it gets a chip of its own. `silverside info` shows the subchannel's
  flags too.
- The About window, the rip log, and the reports name the Git commit that
  Silverside was built from, with "-dirty" when the build had changes that were
  not committed: "Silverside 0.8 (536e697-dirty)". The About window shows the
  build number too, and leaves out the commit in a release, which its Git tag
  names. `silverside --version` shows the commit when `make` built it.

### Changed

- A new app icon: a disc and the arm of its reader, on warm paper, with a
  dark brown version for the dark icon style.
- Settings › Encoding explains ReplayGain, HDCD, and pre-emphasis in fewer
  words; Help has the details.
- The Rip button has the new rip icon. During a rip, level bars hang from the
  top and bounce behind the arm, the laser's spot pulses, and a line in the
  progress bar's colors fills around the edge. It floats over the lower right
  of the track list, so the list has more room; the last tracks scroll out
  from under it.
- The About window and the welcome show the icon on warm paper in light mode
  and on dark brown in dark mode, to match the new icon, in place of dark blue.
- The "nearly the same TOC" chip opens the MusicBrainz page that adds the
  disc's ID to its release, and its tooltip says what the match means. An
  earlier rip that MusicBrainz matched by its track lengths shows the chip
  too, so its disc ID can be added without the disc.

### Fixed

- An album renamed into a folder that already held it lost its own copy of
  each file that the other folder also had. Now the files move only when no
  two of them differ; otherwise the update stops and names the file in the way.
- Encoding stops when two tracks would get the same file name, also names
  that differ only in case or accents, instead of one file replacing the other.
- Rips of the same disc in two drives at once wrote into one folder. Now the
  second rip gets a folder of its own. A rip that stopped in a crash can still
  go on in its folder.
- A repair that verified the disc with tracks from an earlier rip marked the
  first rip's folder as verified, though its files were not the verified
  audio. Now it writes the "… repaired" folder. A repair's report also has the
  checksums and AccurateRip results of the repaired audio.
- Encoding and Check Again check each WAV file against the rip's length and
  checksum, as they already did for FLAC and Apple Lossless files, so a WAV
  file changed after the rip is not taken as verified.
- A re-read that could have come from the drive's cache no longer counts as a
  read that agrees. This happens only when no cache flush can be made away
  from the sectors, as with a short track on a disc with little other audio.
  The report and the log say so. A track longer than the cache needs no
  flush: its own read empties the cache.
- When sectors before track 1 cannot be read, and the rest is silence, the
  report and the log say so: some drives cannot read there, and another drive
  may find a hidden track. A hidden track with unreadable sectors is not
  verified.
- A drive or USB bridge that refuses the C2 flags or the subchannel with an
  I/O error no longer makes good sectors unreadable: Silverside reads them
  without. A damaged sector does not count as a refusal once the drive has
  given the flags or the subchannel. Reads with them fit a USB bridge's 64 KB
  limit. A part of a track read without the flags does not lose the flags that
  the drive gave for the rest of it.
- Damaged CD-Text no longer moves the titles after the damage onto the wrong
  tracks.
- A decoded HDCD track started with the decoder reset, so until the track's
  first code, often 50 ms in, its peaks were not extended and the disc's gain
  adjustment was not applied. Now the end of the track before sets the
  decoder, as in a player that plays the disc straight through, so gapless
  albums have no change at the track boundaries. Albums decoded before keep
  the error until they are decoded again from the rip.
- Encoding a rip of only some tracks lost every track but one from the CUE
  sheet and the report's list of files. Decoding HDCD in place of such an
  album, or of one with a hidden track before track 1, could put one track's
  audio in another track's file.
- A rip pooled with earlier rips could be verified by CTDB while its files
  kept the drive's own read, which differed. CTDB checks the version that most
  rips agree on, and now that version is what the rip saves, with its checksums.
- Decoding HDCD in place of an album, with disc images on, decoded the album
  and then failed: the image was made from the decoded files. The originals
  now stay until the image is written. A WAV album, too, keeps every original
  until all its new files are written, so a failure leaves it as it was.
- Encoding an album in place through a symbolic link now protects its source
  tracks and report. If its disc image cannot be written, the original album
  stays unchanged and can be tried again after fixing the image destination.
- An album renamed or retagged after the rip lost the pre-emphasis and
  copy-permitted marks from its CUE sheet.
- A track that AccurateRip keeps no checksum for, such as a silent one, shows
  "No checksum" instead of "Not accurate", is not counted in the AccurateRip
  chip, and gets two reads instead of four. Check Again corrects an earlier
  rip, and it is now offered for a rip with tracks AccurateRip did not match,
  even when CTDB verified the disc.
- The area under the disc graph no longer gets a little shorter while the
  pointer is over a track.
- A disc that MusicBrainz knows no longer becomes "Unknown Album" when
  MusicBrainz is busy. If the release's own lookup fails after the disc's
  lookup found it, the disc keeps the release's names, without the writers
  and the genre, and the rip log says so.

## 0.7 (2026-10-25)

### Added

- **HDCD recognition:** each track of a rip is checked for HDCD codes. The
  header and the result show the HDCD logo, with "codes only" when the codes
  ask for nothing (a decoder would play the same audio, as on most discs with
  the logo), or "peak extend" or "gain" when an HDCD decoder would change the
  audio. Before the rip, the logo shows when MusicBrainz lists the disc as
  HDCD. The report has an HDCD table for each track, and the encoded files
  of a disc with HDCD codes are tagged `MEDIA=HDCD`, as MusicBrainz names
  the medium.
- About › Acknowledgments and `silverside license` credit FFmpeg's HDCD
  decoder, which Silverside includes under its BSD license.
- `silverside hdcd` looks for HDCD codes in audio files and folders, such as
  rips and albums from before.
- **HDCD decoding**, as an option: a disc whose codes ask for peak extend or a
  gain adjustment can be decoded into 20-bit FLAC or Apple Lossless files
  (HDCD's own resolution; 24-bit for AIFF and WAV) tagged `HDCD=decoded`, with
  ReplayGain measured on the decode. The app asks before it encodes such a
  disc, and advises decoding, except for AIFF and WAV, whose 24-bit files are
  half again as large; Settings › Encoding can answer for every disc (`hdcd`:
  ask, decode, keep; `--hdcd` on the command line). In a set, a disc whose
  codes ask for nothing is decoded too when another disc is, so that the
  discs play at one level. **Decode HDCD…** on an earlier rip makes a decoded
  copy beside the album, as "<Album> (HDCD)" or another name you give, or
  decodes in place of its files, even after the rip's WAV files are gone; in
  place, no file is replaced until every track is decoded and checked.
- `silverside encode` takes an album folder in the library as its input,
  encoding it again from its lossless files, each checked against the rip's
  CRC-32; `--hdcd-copy` writes the decoded copy beside it.

- **Disc images,** off by default (Settings › Encoding, `writeImages`, or
  `--image` on the command line): each disc that is encoded is also written as
  one lossless file with a CUE sheet, from which a burner can make the disc
  again. It goes into a folder of its own (`~/Music/Silverside Images`, named as
  the library's albums), in the library's format, or FLAC when the library is
  AAC or MP3, and is checked against the rip like every file.
- **Choose among the Cover Art Archive's images.** Cover Art Archive… in a
  cover's menu (before a rip, on an earlier rip, and in a set) shows every
  image the archive has for the release, with its type and comment, and uses
  the one you pick, for every disc of a set. Silverside still takes the main
  front by itself, but a release can have better ones, such as a digital
  release's art or a box set's sleeves; a sleeve whose comment names the disc
  is marked "This disc". A badge with the count of images, in the corner of a
  cover, opens it too.
- **A sleeve for each disc of a box set,** when the archive's editors noted
  which discs each sleeve is for (such as *Summer Magic 1985*, with one for
  each show): Use Each Disc's Sleeve gives every disc its own, in the discs
  ripped so far and in the ones ripped later, which show theirs before the rip.
  Each disc's files embed its sleeve; the album folder keeps the set's cover.
- **CD-Text in every language a disc has.** A disc can carry CD-Text in up to
  eight languages, and Japanese discs write it in MS-JIS (Shift-JIS). Silverside
  reads every block, uses the one in your Mac's language if the disc has it
  (else the first), and keeps the others in the report; `silverside cdtext`
  shows them all. Before, only the first block was read, and Japanese text came
  out garbled.

- **Check Again** looks an earlier rip up in AccurateRip and CTDB again, for
  a new release that they did not have at the time of the rip, and checks
  the rip's audio against them: its WAV files, or the album's FLAC or Apple
  Lossless files. The disc is not needed. A set's toolbar has it for every
  disc that can use it, and `silverside check` does the same in a terminal.
- **Use These Names** tags a rip with the disc's CD-Text in place of the
  MusicBrainz names. Show the CD-Text names, click it, and the names become
  edits that you can still change before the rip.

### Changed

- A set's view says where its ReplayGain stands: the album gain over every
  disc once the last disc is encoded (with each disc's own beside it), or how
  many discs are still to be encoded before then.
- A click on a cover shows it at full size in Quick Look, and the cover's
  menu has Quick Look too. Choose Cover… is in the menu; a click still
  chooses one where there is no cover yet.
- The AccurateRip and CTDB columns say in a tooltip what their numbers count.
- The welcome window is shorter, so it fits on a 13-inch MacBook's screen.
- The chips under a disc's names, and after a rip, wrap onto more rows in a
  narrow window. Before, they pushed the album's fields past the window's
  edge, or scrolled out of sight. "Names from" moves above its picker when
  there is no room beside it, in place of one letter to a line.

## 0.6 (2026-10-23)

### Added

- **Play a track** to check it: a play button on each track of the disc in a
  drive, read as a rip reads it, and on each track of an earlier rip, from its
  WAV file or its encoded file. A bar at the bottom of the window has pause,
  a position slider, and stop. One track plays at a time, and a rip or a repair
  on the drive stops it.
- **Track info and disc info:** an info button at the end of each track's
  row shows what MusicBrainz knows of the track (artist, composers, lyricists,
  the album's genre, the recording ID) with the disc's ISRC and, for an
  earlier rip, its checksums and the tags in its encoded file, as a player
  reads them. A disc info button in the header, and in an earlier rip's
  toolbar, shows the release (date, country, status, barcode, labels, release
  group, discs, cover art) and the disc (its IDs, MCN, CD-Text, media type,
  pre-emphasis). The genre shows as a chip in the header. The app looks the
  chosen release up in full when the disc goes in, so all of it is there
  before the rip, and the rip sends no request of its own.
- A composer or lyricist whose name MusicBrainz has in another script, such as
  Արամ Խաչատրյան, is tagged with the name in your language (Aram Khachaturian)
  and shown with both. The report keeps both.
- The Markdown report's track table has a Composer column when MusicBrainz
  names one, and its Disc table the genre.
- **Rip a disc when it goes in** (Settings › General): when MusicBrainz names
  the disc's release for certain and the disc is not ripped yet, the rip
  starts after five seconds, with Rip Now and Cancel in the status bar.
  Otherwise the status bar says why the disc waits for you.
- **Add the files to the Music app** after encoding (Settings › General, or
  `--add-to-music` on `rip` and `encode`), in every format but FLAC, which
  Music cannot read. Music adds them where they are, or copies them if its own
  settings say so. macOS asks once whether Silverside may control Music.
- **Edit an earlier rip's track titles and artists,** in its track table, as
  before a rip. A moment after a change, the encoded files take the new names
  and are renamed; the other files are not touched.
- An earlier rip that is not encoded has an **Encode** button.

### Changed

- **The CTDB check is many times faster.** Its checksums use the system's
  CRC-32, which is the slow part of checking a disc stored at another
  pressing's alignment, and the search for the alignment and the repair of
  the columns run on every core. The status bar says what the check is doing,
  and the log names each entry's shift.
- **Sets.** A multi-disc release among the earlier rips has a view of its own,
  from the sidebar's Sets section or the set chip on a disc: each disc's state
  (still to do, ripped, verified, encoded), the album's names, which every
  disc shares, and its cover. Encode Discs puts the verified discs that are
  not in the library yet there, and Update the Library writes the names and
  the cover into every encoded disc's files, renames the files and the album
  folder as the templates say, and writes the CUE sheets again. The set's
  summary now tells a disc that is ripped but not verified or not encoded
  from one that is done, and a box set's DVD is not counted as a disc to rip.
  A disc that MusicBrainz lists only by its track lengths gets the release
  chosen for the set's other discs. Open a disc's row to see its tracks and
  their results, with each disc's time; double-click a row to show that disc.
- **Back and Forward** arrows in the toolbar, as in a browser: after Show
  takes you from a set to one of its discs, Back takes you to the set again.
  The keys are ⌘[ and ⌘], or ⌘← and ⌘→ when you are not typing in a field.
- **Change the cover after a rip.** Drop an image on an earlier rip's cover,
  or choose one from its menu, and it goes into the rip's folder, the album
  folder, and the tags of the encoded files; the audio is not touched. The
  menu can also put the Cover Art Archive's cover back. A cover you choose is
  kept for the release, so the other discs of a set, and a later rip of the
  same release, get it. `silverside metadata --cover x.jpg --retag` does the
  same from the terminal.
- **ReplayGain tags,** on by default: each track's gain and peak, and the
  album's, measured as EBU R 128 does, written into every format, and listed
  in the rip report. Settings › Encoding, or `encode --no-replay-gain`. For a
  set, the album is the whole set: once every disc is in the library, every
  disc's files get the album gain over all of them, so a show split across
  discs plays at one level.
- **Tracks encode in parallel,** up to four at a time (half the Mac's cores,
  at least two), each still checked against the rip before it goes into the
  library.
- **The log and the report keep the times.** Each line of the rip's log starts
  with the time, so it says when each track, the CTDB check, and the encoding
  finished, and the last line says how long the rip took. The report says when
  the rip started, how long the tracks took (and the longest), the CTDB check,
  the whole rip, and the encoding.
- A later read of a track says how many there can be ("read 2 of up to 4"),
  and the time left says "plus re-reads" while a track is read again.
- Update the Library, and a name changed after a rip, write only the FLAC and
  Apple Lossless or AAC files whose tags change, which matters for a library
  on a network volume.

### Fixed

- An earlier rip's track table showed the names from MusicBrainz, not the
  ones you had edited before the rip.
- The cover art was downloaded after the last track, while the status bar said
  only "Finishing the rip", and with "every image" chosen a release's
  full-size scans could take a minute. The download now runs while the disc
  is read, and the status bar says when the rip is still waiting for it.
- In 0.5, MusicBrainz refused every disc lookup ("lookup failed" for each disc),
  because the lookup asked for relationships that only a release lookup may
  have. The disc lookup is as it was, and a rip looks the chosen release up
  once more for the composers.

## 0.5 (2026-10-23)

### Added

- **Checksums in the rip report:** each track's CRC-32 as Exact Audio Copy
  and XLD print it, the "skip zero" form, and its AccurateRip checksums, so
  that rips can be compared across programs.
- **Test and copy**, off by default: one more read of each track after its
  rip, with its CRC-32 beside the copy's in the report. Settings › Ripping,
  or `rip --test`.
- **The media type** in the report and in `silverside info`: a pressed CD, a
  CD-R, or a CD-RW.
- **More tags from MusicBrainz:** composers, lyricists, the genre, and sort
  names for the artist and the album artist.
- **The report records the encoding:** the format, the encoder and its
  settings, and each track's file. An "Encoded" chip and an Encoding column
  show it, for a new rip and an earlier one.
- An earlier rip shows its cover beside the result.
- A spinner while a rip or a MusicBrainz lookup is under way, and a status
  bar that says what the rip waits for.
- Help › Silverside Website. Acknowledgments names XLD and cyanrip as
  inspirations.

### Changed

- The website is [silverside.app](https://silverside.app). The About window
  opens it, and Silverside gives it to the services it asks.
- The bundle identifier is `app.silverside.Silverside`, the last of the
  rename from CDRip. macOS sees a new app: the welcome shows once more, and
  Fast mode and the window positions start afresh. Rips, settings, and drive
  profiles stay.

### Fixed

- The header said "not looked up" while MusicBrainz was being asked about a
  disc.
- The table of an earlier rip was too wide when the rip report was open.
- The rip report said "1 sectors".
- During a rip, the Rip Disc button stayed blue and dim. Stop takes its
  place, and the button is gray when there is nothing to rip.

## 0.4 (2026-10-22)

### Added

- **A welcome at the first launch.** It shows the CD drives that macOS has
  and asks what a rip should become: Apple Lossless, FLAC, AAC, MP3, or WAV
  files only. Help › Welcome to Silverside opens it again.
- **An About window**, with the version, how many discs you ripped and how
  many tracks are verified, the services Silverside uses, and
  Acknowledgments.
- **The license.** The name "Silverside" and the icon and logo artwork are
  not covered by it. The app shows it from Acknowledgments, and
  `silverside license` prints it.
- **Silverside asks before it replaces files in your library.** When the
  library already has the album, a rip asks after it reads the disc: Replace,
  or Keep the Files, which keeps the rip for later. `silverside rip --encode`
  asks at a terminal, and `--overwrite` now works with `rip` as well as
  `encode`.
- **An Encoding column** in the track table, for each track's file while the
  album is encoded.
- **MP3 turns on by itself** when the LAME encoder is installed while the
  welcome or Settings is open. The environment variable `SILVERSIDE_LAME`
  names another `lame`, or with `none` acts as if there were none.
- **Help for common problems:** how to keep the Music app from opening when
  a CD goes in, why MP3 may not be a choice, and why a rip may not be
  encoded.
- **`docs/cli.md`**, the guide to the command-line tool.

### Changed

- Drives with a disc come first in the sidebar. A disc that goes in while
  the window shows an empty drive brings its drive into view.
- Without LAME, MP3 is left out of the formats in Settings › General (with a
  note), and its options in Settings › Encoding are dimmed.
- Settings › Encoding says what AAC is.
- The app's messages about encoding no longer name command-line options.
- Button titles use the ellipsis character (…).
- The help matches the app: the status names, what a rip folder holds, how
  pooling and repair work, and discs that MusicBrainz does not know.
- The README is for people who use the app, with a section on building from
  source; the command-line details moved to `docs/cli.md`.

### Fixed

- A second rip of a disc that was already in the library failed at the end,
  with "Use --overwrite" in the status bar.
- On macOS 15, the Rip button's disc turned white while it turned.
- The encoding progress counted a pre-emphasis warning as a track.

Checked on macOS 15.6.1 (a full rip, the drive test, and FLAC encoding) as
well as on the current macOS.
