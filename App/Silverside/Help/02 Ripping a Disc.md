# Ripping a Disc

<!-- toc -->

## Metadata

When a disc appears, Silverside reads its table of contents and asks MusicBrainz which releases have
it. The chip under the album name says how sure the match is:

| Chip | Meaning |
|---|---|
| Disc ID match | MusicBrainz knows this exact disc. Point to the chip to see the release (its media, such as CD + Blu-ray, its label, country, and date); click it to open the release in MusicBrainz. |
| Nearly the same TOC | MusicBrainz does not know the disc ID, but these releases have almost the same track lengths: each track within 3 seconds of the disc's. (MusicBrainz also offers releases with only as many tracks and about the same total length, such as other compilations of 20 tracks; Silverside leaves those out, so the disc counts as not in MusicBrainz.) Check the release, and consider adding the disc ID to MusicBrainz: click the chip (an earlier rip shows it too), which opens MusicBrainz at this release with its discs to choose from, or use the link in the release picker for the release selected there. The chip of a release found by its barcode or by your search does the same. You need a MusicBrainz account. If the release is another disc that only nearly fits, click Choose Release and **None of These**: the disc keeps the names you see as its own, and your cover, but not that release's IDs, label, genre, or cover, and it counts as not in MusicBrainz from then on, in the rip too. Choose Release can still name it with one of them. |
| Disc 2 of your 4-disc *album*? | MusicBrainz has this disc ID on another release only, but a release you ripped other discs of has a disc with the same track lengths. Another edition can be missing the disc ID, or the disc ID can be on a wrong release by mistake. If the disc is from your release, click the chip to add the disc ID to it in MusicBrainz, then use Look Up Metadata. |
| Several releases match | More than one release has the disc, and Silverside cannot tell which. Click the chip or Choose Release to choose one. The choice is kept for the other discs of the set. |
| Not in MusicBrainz | No release has the disc. The names come from the disc's CD-Text, or you type them in the header and the track table (Return or Tab accepts a name, and Tab goes on to the next track). A disc you ripped before with names you typed gets those names and that rip's cover again. The files get those names, but no MusicBrainz IDs. Click **Add to MusicBrainz…** to open MusicBrainz's release editor in your browser with these names, the track lengths, and the disc ID filled in; check and complete it there, and submit it (sign in first). Search MusicBrainz first: when it has the release but not the disc ID, click **Add Disc ID…** instead, find the release, and add the disc ID to it. MusicBrainz offers only releases with as many tracks as the disc, so a release whose track list was copied from a cover that counts more tracks than the disc has must be corrected first. Then use Look Up Metadata. An earlier rip of such a disc has these chips too. CD-Text that puts each track's number in front of its title ("01 St. Louis Blues") gives the title without it. When MusicBrainz has the release but not this pressing's disc ID, **Search MusicBrainz…** (also a click on the Not in MusicBrainz chip, and in the Disc menu, ⇧⌘F) finds it by its names, barcode, or catalog number, or by a link to the release that you copy from MusicBrainz in your browser; a release with a disc of as many tracks as yours comes first, **More Results** under them shows the next 25 (up to 100), and the one you choose must have a disc whose track lengths fit. A disc with a barcode in its subchannel (MCN) is looked for by it by itself. For a disc of a box that MusicBrainz does not know, see [Your own sets](#your-own-sets). |
| Lookup failed | MusicBrainz did not answer, after a second try 5 seconds later. This is often brief: the network is not up yet after sleep, or MusicBrainz is busy. Point to the chip to see the error; wait a moment, then click it (or use Look Up Metadata) to try again. Until then, the names come from CD-Text or you type them. |

A disc you ripped before gets a chip, **Previously ripped**, that says whether that rip is verified;
click it to open the rip. For a rip that is not verified, Repair there (with the disc in a drive) is
often quicker than a new rip. Other Releases shows every release that matches. When your edition is
none of them, such as the single-disc edition of a set's first disc, choose Disc › New Release in
MusicBrainz… (or the button in the release picker): MusicBrainz's release editor opens in your
browser with a new release copied from the chosen one, in the same release group, with the same
names and recordings, and with this disc's track lengths and disc ID. The barcode and catalog
numbers are left out, because they belong to the other edition: add your own from the case, check
the format, and submit it. Then use Look Up Metadata. A disc with CD-Text gets a switch between the
MusicBrainz names and the names on the disc. The switch only changes what you see: the rip's tags
come from MusicBrainz. To tag the rip with the disc's names, show them and click Use These Names.
They become your edits to the MusicBrainz names, so you can still change them before the rip, and
Undo Edits goes back. An album name from CD-Text is an album edit, so the other discs of a set get
it too. A disc can have CD-Text in several languages, such as Japanese and English: Silverside shows
the one in your Mac's language if the disc has it, else the disc's first.

The cover comes from the Cover Art Archive: the image that MusicBrainz editors marked as the
release's main front. The archive often has more, such as the art of the digital release or, in a
box set, each disc's sleeve. A badge with a count in the cover's corner says how many there are:
click it (or right-click the cover and choose Cover Art Archive…) to see them all and use another.
Images whose comment names the disc are marked "This disc" and come right after the main front. A
release with no images of its own takes those of another release of the album, as the archive
chooses it, and says "Another release's cover". To pick the edition yourself, right-click the cover
and choose Other Releases' Cover Art…: another release's main front makes all of its images this
release's artwork, and any other image becomes your cover. For an earlier rip or a set, Silverside
then offers to save that release's other images in the Artwork folders too; Download Artwork… in the
cover's menu fills or refreshes them from the Cover Art Archive at any time. For a disc that has
none there, or a better scan of your own, drop an image file on the cover, or right-click it and
choose Choose Cover. It is saved with the rip and embedded in the files. JPEG and PNG are kept as
they are; other formats become JPEG. Click a cover to see it at full size in Quick Look (with no
cover yet, a click chooses one). When the Artwork folder has more images, such as the back and the
booklet, an earlier rip or a set shows how many in the cover's other corner ("+6"), and Quick Look
shows them after the cover: the arrow keys go from one to the next, and a click on the count starts
at the first. To keep a copy of any cover, drag it out to the Finder, or right-click it and choose
Export Cover.

The info button at the end of a track's row shows everything known about the track: the artist, the
composers and lyricists when MusicBrainz names them (with the name in your language beside one in
another script), the album's genre, the length, the ISRC from the disc, and the MusicBrainz
recording ID. All of it goes into the files' tags, and for an earlier rip that was encoded, the
button also shows the tags in the file itself. The info button beside the header's chips shows the
release (date, country, status, barcode, labels, release group, discs) and the disc's own codes (the
disc IDs, MCN, CD-Text, media type). The album, the artist, the date, the genre, and each track's
title and artist can be edited; the rest comes from MusicBrainz as it is.

The **Genre** field starts with the genre that has the most votes in MusicBrainz. Type another, up to
40 characters, or choose one from the menu beside it: the album's other genres in MusicBrainz, the
genres of your earlier rips, and common ones. The whole album has one genre, and every disc of a set
shares it. Clear the field to go back to MusicBrainz's.

To give a track an artist of its own, as for a guest singer, point at its title and click the add
artist button at the end of the title's column, or right-click the row outside the title (its number,
time, or status) and choose Add Track Artist. Select several rows first to add an artist field to
each. The same menu clears a track's edits, back to MusicBrainz's names. On a compilation, every
track already has its artist's field.

## Playing a track

The play button at the start of a track's row plays it from the disc, read the way a rip reads it,
so a track that plays is one the drive can read. A bar at the bottom of the window shows the track,
with pause, a slider to move within it, and stop. An earlier rip's tracks play the same way, from
the rip's WAV files or the encoded files in the library. One track plays at a time; starting a rip,
a repair, or a drive test on the drive stops it.

## Sets

A release with several CDs is a set. Its discs share the album's names, the release choice, and the
cover: a change on one disc reaches the others. The sidebar's Sets section, All Sets, or the "discs
ripped" chip on a disc, opens the set: each disc's state (still to do, ripped but not verified,
verified but not in the library, done), when and on which drive it was ripped, the album's names to
edit (a change is kept when you press Return or leave the field), and the cover. Click the arrow at
a disc's row to see its tracks and their results; Show, or a double-click, opens the disc, and the
Back arrow in the toolbar (⌘[ or ⌘←) returns to the set. **Encode Discs** encodes the verified discs
that are not in the library yet, as Settings say. **Update the Library** writes the set's names and
cover into every encoded disc's files, renames the files and the album folder as the naming
templates say, and writes the CUE sheets again; the audio is not touched. A box set's DVD or Blu-ray
is not counted as a disc to rip.

With ReplayGain on (Settings › Encoding), each disc is measured when it is encoded, and until the
set is complete, each disc's album gain is its own. When the last disc is encoded, Silverside
measures the whole set as one album and writes that album gain into every disc's files, so a show
split across discs plays at one level. Nothing needs to be done for it; the set view shows the album
gain over all the discs, and each disc's own. Update the Library writes it again if it is missing,
for example for discs encoded by an older version.

### Your own sets

The discs of a box that MusicBrainz does not know can still be one album: click **Part of a Set…**
on the first disc, give the set its title, its artist, and its number of discs, and say which disc
this is. When CD-Text's album title says, as "Seven Classic LPs [Disc 2]" does, the title and the
number are filled in. The next disc of the box then offers **Add to “Seven Classic LPs” as Disc 3**,
from its own CD-Text; or choose the set in Part of a Set…. The discs of your set get one album
folder, the disc numbers in their tags, and the album's names and cover in common, as a MusicBrainz
set's do, and the set has its page. Click the "your set" chip to give a disc another place or to
take it out of the set. A disc put in the place of another takes it: the other disc's rips leave the
set and keep the names they had there. A disc that leaves the set keeps its names too, as your own
edits. An earlier rip has **Part of a Set…** under its names too, which brings its files up to date.
A disc that MusicBrainz knows can join your set too, as when a box's last disc turns out to be in
MusicBrainz and the others are not: choose **Disc › Put in Custom Set…**. A disc in your set is
named as the set's, whatever MusicBrainz finds for it; take it out of the set, or choose a release
in Other Releases…, to have MusicBrainz's again. Your sets stay on this Mac, and Add to MusicBrainz
is not offered for them.

## Changing the cover

Before a rip, drop an image on the cover, or choose one from its menu (your own file, or another of
the Cover Art Archive's images), in place of the archive's main front; the cover's menu puts the
archive's back. After a rip, the same works on the rip in Recent Rips: the new cover goes into the
rip's folder, into the album folder in the library, and into the tags of the encoded files, and the
audio is not touched. A cover you choose is kept for the release, so the other discs of a box set
get it, and so does a later rip of the same release.

### A sleeve for each disc

Some box sets have art for each part: *Summer Magic 1985* has a sleeve for each show, and the
archive's editors note which discs each one is for ("Mediums 1–2"). When they have, the picker
offers **Use Each Disc's Sleeve**, and says which discs take which sleeve. The choice is kept for
the release: the discs ripped so far, encoded or not, get their sleeves at once, and a disc you put
in later shows its own before the rip, with nothing to choose. Each disc's files embed its sleeve,
kept as "cover (Disc 2).jpg" beside the set's cover.jpg, which stays the album folder's cover. A
disc that no sleeve names keeps the set's cover. Choosing one cover for the set, or Use the Cover
Art Archive's, ends it.

Often no comment names the discs, but the archive has one front for each disc after the main
front, uploaded in the order of the discs, as for ZZ Top's *The Complete Studio Albums 1970–1990*.
The picker then marks each of those fronts with its disc ("Disc 3") and offers Use Each Disc's
Sleeve too. Check the marks first: they come from the order alone.

When the archive has no sleeves for the discs, or not the ones you want, give a disc a cover of your
own: on an earlier rip of one of the set's discs, drop an image on the cover, choose Choose
Cover…, or choose an image in Cover Art Archive…, and answer **Disc 2 Only** (say) when Silverside
asks which discs it is for. That disc's
files embed it in place of the set's cover, as with a sleeve; for *Anthology*, give discs 1 and 2
the cover of *Anthology 1*, and so on. **Every Disc** gives the whole set the cover instead, and
**Use the Set's Cover** in the cover's menu takes a disc's own away. A new cover chosen for the set
asks whether the discs with their own keep them.

## Changing an earlier rip

An earlier rip's album, album artist, date, and genre can be edited in its header, and its track titles and
artists in its track table, as before a rip. The
album's names are kept for the release, so a later rip of the same release gets them too, and
clearing a field puts MusicBrainz's name back. To tell two editions apart in the library, such as a
remaster and the first CD, change the album name of one: if both were encoded into one album folder,
only that edition's files move to the new folder, and the other's stay. A rip whose album folder
already holds another edition asks first, and offers the album's name with the year, such as
"Bitches Brew [2015]"; Same Folder puts it there all the same, as for discs of one set that
MusicBrainz took for two editions. A name changes when you accept it: press Return or Tab, or click
elsewhere. Tab goes to the next track's title (or its artist), and Shift-Tab back. Then the encoded
files take the new names and are renamed as the naming templates say; files whose names did not
change are not touched. A rip that is not encoded yet keeps the names for its encoding. The album's
names of a set are edited in the set's view, because every disc shares them.

Tags that another program added to FLAC, Apple Lossless, or AAC files stay when Silverside writes the
files again, such as a genre that you typed in a tag editor where Silverside has none. Where
Silverside has a value of its own, such as a title, its value replaces the file's, so change those
names in Silverside. A tag that Silverside wrote before and has no value for now, such as a barcode
that the release no longer has, goes. MP3, AIFF, and WAV files keep only Silverside's tags.

A rip tagged with the wrong release, such as another edition of the album, or a disc that
MusicBrainz did not know at the rip and has since, can take another release with **Change
Release…**: in the rip's header, in the Disc menu, or in the menu of the rip in Recent Rips and Rip
History. Choose from the releases that have the disc (Look Up Again asks MusicBrainz again, for one
added since), or click **Search MusicBrainz…** to find one by its names, barcode, or catalog
number, or paste a link to the release in MusicBrainz. After you add the disc ID to the release in
MusicBrainz (the "nearly the same TOC" chip, or Add Disc ID…), **Disc › Look Up Metadata** (⌘L) on any disc of the release asks MusicBrainz again and updates
every rip of it. The rip's report, and its encoded files' tags, names, and CUE sheet, change to the
new release, and the cover too if the Cover Art Archive has one; the audio does not change, and no
disc is needed. Names you changed on the rip go back to the release's, unless you turn on **Keep my
track titles**: then each track keeps the title it has now, and the album's names, the date, the
composers, and the MusicBrainz IDs are the new release's. Each disc of a set changes on its own, so
a set whose discs were tagged as two editions becomes one set when they have the same release; the
other discs in the album folder then get the album gain over the whole set.

When the rip's release is another disc that MusicBrainz found because its track lengths nearly fit,
and MusicBrainz does not have your disc, click **No Release** in Change Release. The rip keeps the
names it shows now, as its own, and its cover; the release's IDs, label, barcode, and genre leave
its report and its files' tags. The names you gave it, and a cover you chose on this disc, stop
being that release's, so a real copy of that release does not get them (a cover chosen on a real
copy stays), and the disc counts as not in MusicBrainz from then on: in a drive, it gets this rip's
names again.

A rip that is not encoded has an **Encode** button, which encodes it into the library as Settings
say. Only a verified rip is encoded; see
[Verification](help:verification#when-tracks-stay-unverified) for what to try with one that is not.

## Read modes

- **Secure** reads each track once and checks it against AccurateRip and CTDB's checksum of the
  track. A track that does not match is read again, and the sectors that read differently are
  re-read until two reads agree. Then the whole disc is checked against CTDB and, if it still has
  errors, repaired with CTDB's repair data. Use Secure unless you have a reason not to.
- **Fast** reads each track once. It is for clean discs when time matters, or to see what a drive
  makes of a disc before a secure rip.

## Options for one rip

The Options button in the toolbar holds choices for the next rip only:

- **Folder.** By default a rip's folder is named from the release, in the rips folder. Choose
  another for this rip.
- **Pool earlier rips of this disc.** On by default when the rips folder has a rip of the same disc.
  A track that an earlier rip got accurate replaces one that is not, and where the rips disagree,
  the CTDB repair has more versions to work with.
- **Read every track again.** Off by default: a track that an earlier rip has a copy of that
  AccurateRip says is accurate is kept, not read again (see below). Turn it on for a fresh read of
  every track.
- **Offline.** No AccurateRip, CTDB, or drive offset list. The names come from the lookup already
  made. [Repair](help:verification#repair) can check the rip later.

The Secure or Fast choice is kept between launches.

## While it rips

The status column shows each track's progress: the read, later reads (up to four in all, until two
agree), and rounds of re-reads of the sectors that differ (up to sixteen; fewer when an earlier
track matched CTDB and its repair after the rip can fix the rest). The status bar shows the whole
rip, the drive's speed, and the time left. Under it, a graph shows the whole disc by position, each
track to scale: a bar marks sectors with trouble, and its height is how many of the sectors at that
spot are marked. Dim orange is a sector the drive flagged, orange one that reads disagreed on and
then settled, blue one that never agreed but CTDB fixed, and red one that never agreed or could not
be read. The line is the read under way. Hold the pointer over a track for its numbers.

Behind another app, the Dock icon shows a progress bar, and when the rip is done, the icon bounces
and a notification says how it went (macOS asks once whether Silverside may send notifications).

While a rip, an encoding, or a repair runs, the Mac does not go to sleep by itself, and the display
can sleep without slowing the rip. A laptop whose lid you close still sleeps, unless it is on power
with an external display.

Stop ends the rip after the read under way. The tracks ripped so far stay in the folder. When the
folder already holds a finished rip of the disc, that rip stays as it was until the new rip has read
every track, so a rip stopped part way leaves the earlier one ready to encode or repair; the stopped
rip's tracks wait in a hidden folder inside it for the next rip. A later rip of the same disc, in
this drive or another, goes into the same folder and keeps each of those tracks that AccurateRip
says is accurate: it reads only the others, then checks the whole disc with CTDB as usual. So a disc
that one drive struggles with can be finished in another, without reading again what is already
right. When the disc goes in, a chip such as **14 of 16 tracks ripped before** says so; the status
column marks those tracks "From an earlier rip". It works the same for the copies in earlier rips
that pool with this one. A disc that is not in AccurateRip has every track read.

## HDCD

HDCD (High Definition Compatible Digital) discs were mastered to hold more dynamic range than a
standard 16-bit CD can, yet they can still play in every CD player. Dynamic range is the difference
between the quietest sounds and the loudest sounds that the disc can reproduce, usually expressed in
decibels (dB).

The HDCD mastering process hides inaudible control codes in the lowest bit of the audio samples. A
decoder that understands these can restore more dynamic range, up to about 20 bits of resolution.
Only a player with an HDCD decoder reads these codes, and there are two types of changes they can
ask for:

- **Peak extend:** the loudest peaks were compressed by up to 9 dB to fit on the disc. The decoder
  expands them again.
- **Gain** (also called Low Level Range Extend): passages were raised by up to 7.5 dB to fit on the
  disc. The decoder lowers them again, and their finest detail goes below the 16 bits that a CD
  holds.

On a standalone CD player that doesn't support HDCD, which is most of them, or in a typical CD
ripping app, you hear the standard 16-bit version of the disc, which is slightly compressed in
dynamic range if the disc uses peak extend. HDCD decoding unlocks the full 20-bit dynamic range when
applicable. However, it's important to note that HDCD is a proprietary mastering process that
includes more than just the dynamic range extension; it includes psychoacoustic noise-shaping and
specialized dithering algorithms that can improve the sound even on standard 16-bit playback,
generally by reducing audible noise. Technically, it slightly increases total noise, but moves most
of it to inaudible regions of the spectrum. Often, CD releases that carry the HDCD logo have been
through this mastering process but don't necessarily enable the peak extend or gain features
discussed above. In these cases, Silverside encodes the files as standard 16-bit audio that still
benefits from the HDCD mastering process.

### What Silverside finds

The HDCD logo on a disc, or HDCD codes in its audio, does not mean that the disc uses peak extend or
gain. Many discs were mastered with HDCD equipment or processes that put the codes in the audio, but
on most releases, the codes do not enable the peak extend or gain features on playback. An
HDCD-enabled player then plays the disc exactly as a player without one does. Therefore, Silverside
only offers to decode a disc whose codes ask for peak extend or gain, and never one with the logo
alone. As mentioned above, even when peak extend or gain features are not enabled, the HDCD
mastering process can still benefit the overall sound quality.

Silverside looks for these codes in every track it rips, and the header (or the results of an
earlier rip) shows what it found, with the HDCD logo:

- **codes only:** the codes ask for nothing, so you get a standard 16-bit rip with the samples
  exactly as written, and nothing to decode. Most discs with the HDCD logo are like this.
- **peak extend** or **gain:** a decoder changes the audio. These discs are worth decoding to 20-bit
  lossless.

Before the rip, the logo with "per MusicBrainz" means that MusicBrainz lists the disc as HDCD. The
rip determines it: some discs with the logo have no codes, and some without it have them. The report
lists the codes of each track. For rips from before, `silverside hdcd` looks for the codes in WAV,
FLAC, AIFF, and Apple Lossless files.

### Decode, or keep as pressed

When a disc's codes ask for peak extend or gain, Silverside asks before it encodes, and recommends
Decode for every format but AIFF and WAV. Settings › Encoding can give one answer for every disc.

- **Decode** gives the audio as an HDCD player plays it. FLAC and Apple Lossless files are 20-bit,
  so they keep the detail that the decoder puts below 16 bits; AIFF and WAV files are 24-bit. For
  AAC and MP3, decode now or never: a lossy encode removes the codes, so a lossy file of the disc as
  pressed can never be decoded.
- **Keep as pressed** makes files that are bit for bit the disc, with the codes still in them.
  Nothing is lost: Decode HDCD… can make a decoded copy at any time, and a few players decode such
  files as they play them. This is the usual choice for AIFF and WAV.

Decoded files:

- **are about 6 dB quieter** than the disc, because the decoder leaves room for the peaks that it
  expands. ReplayGain, measured on the decoded audio, sets the level again in players that read it
  and should even out this effect.
- **are larger** in lossless formats: about 5% for FLAC, a third for Apple Lossless, and half again
  for AIFF and WAV. AAC and MP3 files are no larger.
- **are tagged** `HDCD=decoded`. Every file of a disc with HDCD codes, decoded or not, is tagged
  `MEDIA=HDCD`.

In a set, a disc whose codes ask for nothing is decoded too when another disc of the set is, so that
every disc plays at one level. Its decode is the same audio, 6 dB quieter; ReplayGain evens out the
level.

### Decode an earlier rip

**Decode HDCD…** in an earlier rip's toolbar decodes it later, into any format:

- **Beside the album:** a copy with its own folder and album title, such as "Dozin' at the Knick
  (HDCD)", so that players list both. You can change the part after the title, such as "(HDCD AAC)"
  for a second copy.
- **In place:** the album's files become the decoded files.

Silverside decodes from the rip's WAV files. If they are gone, it uses the album's lossless files,
and first checks each one against the CRC-32 of the verified rip.

## DTS-CDs

A DTS-CD holds surround sound, usually 5.1, coded as DTS in place of the usual audio, for a player
or receiver with a DTS decoder. Other players play it as loud static. Without ffmpeg, Silverside
does not play it, and says to install ffmpeg. The disc rips like any other, bit for bit, and
AccurateRip and CTDB check it as usual.

Silverside finds the DTS stream in each track while it rips, and the header shows a DTS chip. Before
it encodes such a disc, it asks what to write:

- **The album as the disc has it, and a decoded copy beside it** (the advice): the album keeps the
  stream bit for bit, for a DTS receiver, and a copy with its own folder and title holds the decode.
  The album's title ends with the stream's layout, such as "Forever Yours (DTS 5.1)", so that it is
  not taken for audio that any player plays; the copy is "Forever Yours (5.1)".
- **The decoded album only,** under the album's own title: "Forever Yours".
- **The DTS stream only,** as "Forever Yours (DTS 5.1)" ("Forever Yours (DTS)" without ffmpeg, which
  finds the layout).

An album encoded before Silverside 0.9.8 kept the stream under the album's own title, and its copy
was "… (DTS 5.1)". While that album is in the library, encoding the rip again keeps those names.

Decoding needs [ffmpeg](https://ffmpeg.org), a free program that Silverside runs separately, as it
runs LAME for MP3. Install it with Homebrew (brew.sh), in Terminal: `brew install ffmpeg`. Without
it, the album keeps the stream, and Decode DTS… can make the copy later. With it, the preview plays
a DTS track decoded, mixed down to stereo.

The decoded files:

- **have every channel,** named in the file, so players route them: FLAC, Apple Lossless, AAC, or
  AIFF (FLAC in place of WAV, and AAC in place of MP3, which cannot hold them).
- **are 20-bit** in FLAC and Apple Lossless, the resolution of a DTS-CD's source audio, which the
  stream names; 24-bit if it names 24.
- **are gapless:** the stream runs on across the tracks' starts, so each track is decoded with the
  end of the track before it and the start of the track after, and the tracks one after another are
  the decode of the whole disc.
- **are tagged** `DTS=decoded`, with ReplayGain measured as EBU R 128 measures surround sound. Every
  file of a DTS-CD is tagged `MEDIA=DTS CD`. The stream gets no ReplayGain, as it is not audio a
  player plays.

AAC and MP3 would turn the stream itself into noise, so with those formats Silverside writes the
decode alone, or keeps the rip and encodes nothing.

**Decode DTS…** in an earlier rip's toolbar decodes it later: a copy beside the album, in any format
that holds surround sound, or in place of the album's files, which then takes the album's own title.
If a folder in the library already has that title, such as the stereo edition of the album, nothing
changes, and Silverside says so.

## A hidden track before track 1

Some discs hide a song before track 1, where a player reaches it only by rewinding from the start of
track 1. Fall Out Boy's *Folie à Deux* has "Lullabye" there, 2:18. Silverside reads that part of the
disc first, when it rips track 1, and keeps it as track 0 if it is not silence. Most discs have a
fraction of a second of silence there instead, and get no track 0.

The track table shows it as row 0 when MusicBrainz names a hidden track, or when the gap before
track 1 is 5 seconds or longer; a rip that finds one adds the row. Its checkbox follows track 1's,
and while track 1 is chosen the status bar says "and the hidden track". AccurateRip and CTDB do not
cover this part of the disc, so its check is that two reads agree: its status says "Reads agree",
not "Verified". It is encoded as track 0, named from MusicBrainz, and the CUE sheet puts it before
track 1, as on the disc. Some drives cannot read before track 1; the log then says so, and another
drive may find the track.

## Silent tracks

Some discs have tracks of nothing but digital silence. Nine Inch Nails *Broken* has 91 tracks of a
second each, so that its two hidden songs are tracks 98 and 99; some test discs have them too.
Silverside rips and verifies every track, so AccurateRip and CTDB check the whole disc. Then, before
it encodes, it asks whether to leave the silent tracks out of the album:

- **Leave out:** no files for them, and no lines in the album's CUE sheet. The other tracks keep the
  disc's numbers, so the hidden songs stay tracks 98 and 99.
- **Keep:** a file for each, as for any track.

A disc image keeps every track either way. An album encoded again later can take the other answer:
the silent tracks' audio is zeros, so nothing is lost.

## Pre-emphasis and other flags

**Pre-emphasis** is a type of noise reduction from the first years of the Compact Disc. The
mastering boosts the treble, up to about 10 dB in the highest frequencies, and a compliant CD player
is supposed to cut the treble by the same amount when it plays (de-emphasis). The cut also lowers
the hiss that the conversion adds, which mattered because the earliest converters were noisy; some
players' converters were only 14-bit. Better recorders, converters and mastering soon made
pre-emphasis unnecessary, so it is rare, and almost no disc made after the mid-1980s uses it.

A flag or indicator can be embedded in each track at the factory that tells the CD player to
de-emphasize the track upon playback, but this flag will not be present in the raw samples in the CD
audio, and that information is usually lost by rippers. A ripper that ignores the flag makes files
that still have the boost, and music apps play them too bright and harsh. A disc marks it for each
track, either in its table of contents or in its subchannel (data beside the audio), or in both;
some discs mark it in one place only. Silverside reads both while it rips and a rip with
pre-emphasis shows a chip in the header.

Before it encodes such a disc, Silverside asks what to do with those tracks, and advises
De-emphasize. If a disc really has pre-emphasis, this is almost always what you want: the files then
sound as the disc should in a proper CD player.

- **De-emphasize:** the audio as a CD player plays it, in 20-bit FLAC or Apple Lossless files
  (24-bit AIFF and WAV), tagged `DE_EMPHASIZED=yes`. The rounding at 20 bits is far below the disc's
  own noise. ReplayGain is measured on the result, and the disc's other tracks stay bit for bit as
  pressed.
- **Keep as pressed:** files bit for bit the disc, tagged `PRE_EMPHASIS=yes`, for a player that
  takes it out itself.

Settings › Encoding can give one answer for every disc. The CUE sheet marks the tracks kept as
pressed (`FLAGS PRE`), and not the de-emphasized ones, so that a player does not take the boost out
twice. A disc image keeps the disc as pressed, with its marks. The filter follows the curve of the
CD standard (IEC 60908) within 0.1 dB from 20 Hz to 20 kHz.

The rip log and the report list every track's flags, and where each came from: pre-emphasis,
**digital copy permitted** (a flag from the 1980s that copying software was meant to obey), and
**four-channel audio**, which early versions of the CD standard describe but no released disc is
known to use (the 1999 edition assigns that flag to broadcasting use). If a disc has the
four-channel flag, the result shows a chip. If you find one of these, please let us know.

## Where the files go

Each rip gets a folder in the rips folder (Settings › General), named from the release: the WAV
files, `disc.json` and `Rip Report.md` with every detail, and the cover. With "Encode the disc into
the library" on, the album is encoded into the library after the rip, with the cover, the report,
and a CUE sheet in its folder; the files carry the names and credits from MusicBrainz, and
ReplayGain loudness tags unless Settings › Encoding turns them off. Then a rip whose tracks are all
verified and encoded is deleted, unless you keep it. Settings › Encoding can also write a disc image
of each disc: the whole disc in one file, with a CUE sheet.

Beside each report, `Rip Report.log` gives the rip in the layout of Exact Audio Copy's logs
(Settings › Ripping › Write EAC-style log): the drive and its settings, the TOC, and each track's
file, peak level, read speed, quality, CRC-32s, and AccurateRip result, then the CUETools DB result
for each track. It has the same CRC-32s and AccurateRip checksums that EAC gives for the same disc,
so the two can be compared. It names Silverside as the program that wrote it, and has no EAC log
checksum, which only EAC can make, so log checkers that score only EAC's logs may not score it. What
EAC's layout has no place for, such as pre-emphasis found in the Q subchannel, HDCD, and repairs
with CTDB's data, is at its end. "Track quality" there is the share of a track's sectors that read
the same the first time, with no re-read.

### Enhanced CDs

Some CDs from the late 1990s and the 2000s, often marked "Enhanced CD" or "CD Extra", have a data
track after the music with extras for a computer: videos, photos, lyrics, links, or a program to
show them. A chip in the header shows such a disc. The first time you rip one, Silverside asks
whether to save the data track; the answer can be kept for every disc (Settings › Ripping).

Many of these discs are hybrids, for both Windows and the classic Mac OS of the time. The data track
then holds two file systems side by side: one for Windows (ISO 9660, with long names in Joliet), and
one for the Mac (HFS, behind an Apple partition map). Files that both use, such as the pictures and
movies, are usually stored once; each side also has files of its own, such as a Windows program and
a Mac one.

A saved data track goes into the album's folder twice:

- **`Data track.iso`**, a disc image of the whole track, exactly as it is on the disc, with both
  file systems. It is the complete copy. The empty sectors at the track's end, after its file
  systems, are not read but written as zeros, which is what they hold: some drives cannot read them,
  and one stopped answering there.
- **A `Data track` folder** with the files of the Windows side, copied out with their long names and
  dates, so the pictures, videos, and web pages open with a double-click. Files that only the Mac
  side has are not in it, and neither are Mac resource forks. Programs written for the computers of
  that time usually do not run, but they are kept.

The image does not open in today's macOS. The Mac side is in HFS, which macOS no longer reads, and
the Windows side counts its sectors from the start of the disc rather than the track (the report
says where the track starts), so programs that expect a standalone image look in the wrong places.
To reach the Mac side, open the image in a classic Mac emulator, such as SheepShaver or Basilisk II,
or in a tool for HFS volumes. Its addresses start at the track, so the image burned to a CD-R should
also mount on a real classic Mac. The Windows side of such a burned disc does not read correctly;
use the folder instead.

The data track is read after the music's rip is complete and its report written, so a data track
that cannot be read costs nothing of the music: the rip shows a "Data track not saved" chip that
says why. To save it later, or to save the data track of a rip that left it out, put the disc in a
drive and choose **Disc › Save Data Track**, with the drive or the rip selected (an earlier rip also
has the button in its toolbar). It reads only the data track, not the music, and another drive may
read it. Once the newest rip of the disc has its data track, the disc's chip says "data track
saved". The image goes into the rip's folder, and into the album folder with its files if the rip
was encoded.

Silverside does not yet copy a whole Enhanced CD, the music and the data track together, into one
image that could be burned again or kept for an archive (in the CloneCD format, which keeps both
sessions and the subchannel). That is planned. For now, the rip keeps the music, verified, and the
data track as above.

On such a disc, a drive that can read past the end of the music reads the last track to its end;
otherwise its last few samples are silence, as the report says.

### CD+G graphics

Karaoke CDs, and a few others, carry pictures or lyrics beside the music, in a part of the disc that
CD players skip (the subchannel). A CD+G player, or a karaoke machine, shows them on a TV. The
disc's logo beside the Rip button shows such a disc as CD+G, or CD+EG.

In a drive that gives the subchannel (most do; the HL-DT-ST BU50N does not), the rip saves each
track's graphics before its music, as `Track 01.cdg` and so on. The graphics carry their own error
correction, which the rip applies, and a part damaged past it, or with a correction a second read
must confirm, is read again. The report has a table of what was saved.

The encoding puts each track's `.cdg` file beside its music file in the album's folder, with the
same name, such as `01 What's on Your Mind.cdg` beside `01 What's on Your Mind.flac`. Karaoke
programs and VLC pair the two by their names. An update of the library renames them together.

**A video.** The first time you rip such a disc, Silverside asks whether to make a video of the
graphics, and with which audio; the answer can be kept for every disc (Settings › Ripping). The
video shows the graphics as a CD+G player draws them, over the music: the whole disc in one `.m4v`
file, with a chapter for each track, named by its title. It plays in QuickTime Player, the TV app,
VLC, and on most TVs and phones.

- **Apple Lossless** keeps the music exactly as ripped.
- **AAC** makes a smaller file, for a phone or a tablet.

The video is made after the encoding, into the album's folder, named after the album; for a rip that
is not encoded, into the rip's folder. To make a video later, or another with the other audio,
choose **Make Video** in an earlier rip's toolbar. It needs the rip's WAV files, or an album in a
lossless format with its `.cdg` files.

**CD+EG.** A few discs, most from Japan around 1990, have CD+EG graphics too (CD+Extended Graphics):
pictures in 256 colors, and effects such as dissolves between two pictures. A CD+EG player, such as
a Sega Saturn, shows them; a CD+G player shows the same disc in 16 colors, often with simpler
pictures. For such a disc, the question also asks which picture the video shows: the 256 colors, the
16 as a CD+G player shows them, or both, each in a file of its own ("… (CD+G).m4v") to compare. Make
Video has both too. The `.cdg` files keep everything, and karaoke programs show the CD+G picture.
