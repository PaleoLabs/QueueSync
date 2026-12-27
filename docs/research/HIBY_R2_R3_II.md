# HiBy R2 II, R3 II and R3 Pro II: research notes

Stock firmware, and Sonix on the R3 Pro II ("Sonix on the R3 Pro II" below).

Checked 2026-12-04 for "HiBy R2 II, R3 II and R3 Pro II players" (#34).
No one on the project has one, so every fact here is 🔶 until a device
check. None runs Android: all run HiBy OS (Linux) and show up as USB
storage. The R3 II (2025) and R3 Pro II have built-in definitions
(`hiby.r3ii-2025`, `hiby.r3proii`) made from this note; the R2 II and R3 II
(2023) are still research only.

**Two generations, and two R3 IIs.** HiBy sells an "R3 II" (2023) and an
"R3 II (2025)" with separate guides and firmware ("not available for"
the other, HiBy help center).

- R2 II and R3 II (2023): Ingenic **X1000E**, HiBy OS on **Linux 3.10.14**,
  an older platform than the R1.
- R3 II (2025) and R3 Pro II: Ingenic **X1600E**, **Linux 4.4.94**, the
  R1's platform. HiBy's X1600E FAQ covers "R3PROII, R3II (2025), R1".

So the R3 II (2025) and R3 Pro II can start from the R1 (stock); the R2 II
and R3 II (2023) are close but not the same, and may need their own issue.

## Strongest sources

- HiBy guides (user manuals):
  https://guide.hiby.com/en/docs/products/audio_player/hiby_r2ii/guide,
  …/hiby_r3ii/guide, …/hiby_r3ii_2025/guide, …/hiby_r3proii/guide
- HiBy spec pages: …/hiby_r2ii/spec, …/hiby_r3ii_2025/spec, …/hiby_r3proii/spec
- HiBy X1600E FAQ (playlists, covers, track limit):
  https://guide.hiby.com/en/docs/question/audio_player/x1600_r
- HiBy firmware: …/hiby_r3ii_2025/firmware, and the help center
  (all four models' notes): https://store.hiby.com/apps/help-center
- Sonix Player source, `src/system/device/usb.c` (USB identity of stock
  R3 Pro II, as Sonix copies it): https://github.com/Tartarus6/sonix-player
- Head-Fi R3 thread (playlist reports):
  https://www.head-fi.org/threads/the-hiby-r3-i-removed-info-on-earlier-r3-versions-added-r3-ii-specifications.872288/
- Launch dates: PhileWeb R2 II (2023-08) and R3 Pro II (2025-09);
  Head-Fi R3 II announcement, thread 969585 (2023-09-01).

## Hardware

| | R2 II | R3 II (2023) | R3 II (2025) | R3 Pro II |
|---|---|---|---|---|
| Chip / OS | X1000E, HiBy OS Linux 3.10.14 (spec) | X1000E, Linux 3.10.14 (guide) | X1600E, Linux 4.4.94 (spec) | X1600E, Linux 4.4.94 (spec) |
| Built-in memory | 1 Gbit system flash; "the player itself does not have storage" for music (guide) | none for music (guide) | 1 Gbit system; none for music | 1 Gbit system; none for music |
| Card | one microSD, up to 2 TB | one microSD, up to 2 TB | one microSD, up to 2 TB | one microSD, up to 2 TB |
| Released | on sale 2023-08-25 (PhileWeb) | announced 2023-09-01 (Head-Fi) | firmware 1.0 built 2024-11-19 | on sale 2025-09-19 (PhileWeb) |
| Latest stock firmware | V1.2, no date (help center) | V1.4, no date (help center) | V1.3, no date (help center); guide page stops at V1.1, 2025-01-06 | V1.6, 2026-11-26 (help center) |
| Track limit | unknown | unknown | 5,800 (6,200 with CUE) (FAQ) | 5,800 (6,200 with CUE) (FAQ) |

Firmware notes that matter for syncing (help center, guide):
- R3 II (2025) V1.1 fixed "USB storage not working on MacOS" (same kind of
  fix as R1 1.2). Older 2025 units may not mount on a Mac.
- R3 Pro II V1.3 fixed "incorrect song count during library scans";
  V1.4 fixed "incomplete song scanning" and garbled WAV text.
- R3 II (2023) V1.2 added an English/non-English scanning option that
  changes track sorting.
- R2 II V1.2 added "Speed Up" and clip repeat (not an audiobook mode).
- Updates: Wi‑Fi (*Firmware update → Via OTA*) or a `.upt` file in the
  card root (*TF card upgrade*); R2 II manual names it `r2ii.upt`. Other
  file names are not given. Forced upgrade differs by model: R2 II holds
  previous-track at power-on; R3 II and R3 Pro II hold play/pause + power
  (R3 Pro II also Vol+ at power-on) (guides).

## Connecting

- USB mass storage. No guide mentions MTP (all four guides).
- R3 II (both) and R3 Pro II: *System → USB working mode* = Automatic,
  Device or OTG. **Only the R3 II (2023) guide** also has *USB device
  mode* = **Storage** or Audio; the R3 II (2025) and R3 Pro II guides
  don't (re-read 2026-12-07), like the R1's. This note first gave USB
  device mode to all three, and the definitions told people to set it;
  corrected to *USB working mode → Device* only, as for the R1. R2 II's
  guide has one *USB mode* setting: Storage or Audio.
- File systems: FAT32, exFAT, NTFS; MBR or GPT (specs). macOS can't write
  NTFS (guides), so exFAT or FAT32.
- **USB identity (R3 Pro II only, from Sonix's source, not a device):**
  vendor `0x32BB` (HiBy), product `0x0101`, manufacturer "HiBy", product
  "R3 Pro II", disk "HiBy R3 Pro II U-DISK". Sonix says these are what
  stock writes ("the stock firmware gives its storage gadget" 0x0101;
  0x0004 is its USB DAC id). So R1 and R3 Pro II share vendor and product
  ID; only the product string tells them apart, as the R1 note says.
- **R2 II, R3 II (2023) and R3 II (2025): no USB ID or string found.**
  Probably HiBy's 0x32BB, but unknown.
- Drive name: whatever the card's volume label is; nothing says otherwise.

## Music

- Formats (specs, R2 II, R3 II (2025), R3 Pro II): MP3, AAC, WAV, AIFF,
  Apple Lossless, plus FLAC, APE, DSD, WMA, OGG. So all five formats
  Apple's apps give. R3 II (2023) spec page not read; assume the same only
  after a check.
- Library: *Music update mode* Manual or Automatic; Automatic rescans
  when a card is inserted or USB is plugged in; manual *Update database* /
  *Song Scan* (guides). R3 Pro II guide says Manual is the default; the
  others don't say.
- Order: R3 II (2023) has a scan option that changes sorting (V1.2).
  Folder playback and file-name vs tag order otherwise unknown.
- Lyrics: `.lrc` with the same name, same folder (guides).

## Covers

- Embedded and external pictures; `.png`, `.jpg`, `.jpeg`, `.bmp` (guides).
- Order, guides (all four): same-name image, then a picture named
  `folder`, `cover`, `front`, then embedded. (This note first read
  "file name folder" as a folder named after the file.) X1600E FAQ: embedded first, then
  same-name, `front`, `cover`, `folder`. They disagree; `cover.jpg` is
  read either way.
- Size: "no more than 1024×1024" (guides); FAQ: JPG unlimited, PNG 1024,
  BMP 2048. Same conflict as the R1; 500 px is safe.

## Playlists

- X1600E models (R3 II 2025, R3 Pro II), FAQ: `.m3u` and `.m3u8`; UTF-8
  (BOM recommended), UTF-16 or ASCII; imported/exported playlists live in
  `playlist_data` on the card. Relative paths recommended; absolute paths
  use `a:` (first card), `b:` (second), `c:` (OTG). Same as the R1.
- **FAQ wording differs from the R1 note:** "the m3u file must sit in the
  same folder as the songs" for relative paths. The R1 guide shows `..\`
  paths from `playlist_data`. Which is right on these models is unknown.
- HiBy's guides: the R3 Pro II's has a Playlist entry (create, export,
  import; it links to the FAQ above). **The R3 II (2025) guide has no
  playlist section at all**, so for that model playlists rest on the
  X1600E FAQ alone.
- X1000E models (R2 II, R3 II 2023): guides only say playlists can be
  created, exported and imported (*Load playlist*); no format given.
- Users (Head-Fi R3 thread, older R3/R3 Pro and an R2 II owner):
  `playlist_data` appears once you save a playlist on the player; copied
  files show after *Load playlist*; errors "playlist couldn't be found" or
  "already a playlist with the same name"; an R2 II owner could only see an
  imported playlist after copying its songs into a new one. One user says
  the track number had to come before the file name. Old reports.
- Unknown: forward slashes (HiBy only shows backslashes), whether loading
  is automatic, CRLF vs LF.
- **The R1 on HiBy 1.6 (checked 2026-12-16, #24)**, on the same platform:
  forward slashes, CRLF and LF all work, and new or changed playlists come
  in only with *Load playlist*. The R3 II (2025) and R3 Pro II probably do
  the same, but no one has checked one, so their definitions still say the
  player reads playlists itself.
- Verdict: playlists **on** for the X1600E models (same format as R1),
  **unknown** for the X1000E models until a check.

## Audiobooks and podcasts

- No audiobook or podcast mode in any guide or changelog. `.m4b` not
  mentioned (the R1 got it in 1.4). E-books are `.txt` only. Both **off**.

## Hidden files

- Nothing found on `._*` or `.DS_Store` for these models. Whether the scan
  lists `._` files as songs is unknown.

## Third-party firmware (not part of #34)

- **Sonix Player** ships an `r3proii.upt` with every release beside
  `r1.upt` (see HIBY_R1.md). A firmware choice on the R3 Pro II since
  2026-12-27 (#391), next section. No firmware found for R2 II or
  either R3 II.

## Sonix on the R3 Pro II (#391)

Read 2026-12-27 by two readers, each on their own: README, FEATURES.md and
the source of 1.3.4 (https://github.com/Tartarus6/sonix-player). Nothing was
installed or seen on an R3 Pro II, and no firmware file was downloaded.
**Doc** = README or FEATURES.md; **source** = read in the code.

- **One program runs on both players** (doc, source): it takes the model from
  `system-info.json`. Screen, DAC, buttons and the update file differ;
  folders, playlists, covers and menus don't. The English texts are the same
  but for the screensaver picture size (480x720 here).
- **Audiobooks** (doc, source): `Audiobooks` in the card's top level, any
  subfolder, place kept per book. **New books need a scan by hand** (source):
  *Audiobooks → gear icon → Scan audiobooks*; *Detect changes* covers only
  music.
- **Podcasts** (doc, source): `Podcast`, one folder per show, one level deep,
  place kept per episode; *Streaming → Podcasts → On the card*. At most 128
  shows and 400 episodes per show listed (source). No video.
- **Music** (doc, source): all five of Apple's formats, and FLAC. You choose
  the folders to scan; `Audiobooks` and `Podcast` are never scanned as music.
  No limit on songs, sample rate or bit depth found. Paths of 512 bytes or
  more are skipped (source).
- **Playlists** (source; FEATURES.md names only `.m3u`): `.m3u` and `.m3u8`
  from the card's top level, `Playlist` or HiBy's `playlist_data`, imported by
  hand. Relative paths with `..`, either slash, BOM and CRLF are fine; 5,000
  songs each. **The import screen lists at most 24 files,** imported ones
  included, so the rest can't be brought in. Also in 1.3.3, so on the R1 too;
  a change lifting it was proposed to Sonix (pull request 214, open).
- **Covers** (source): the picture inside the song first, then one beside it:
  named like the song, like the folder, then `cover`, `folder`, `front`…;
  JPEG or PNG. No pixel limit found. Shown in lists, Now Playing and Cover Flow.
- **Photos:** no photo library; the file manager opens pictures (doc).
- **Top-level names** (source): `Audiobooks`, `Podcast`, `Playlist`, `Ebook`,
  `Games`, `PEQ`, `Screensaver`, `Bootlogo`, `Screenshots`, `radio.txt`,
  `sonix_player`, `r3proii.upt`, `.opml` files and the hidden `.local`.
  `batlog.txt` is only in a line that's switched off; it stays reserved, as on
  stock.
- **Menus** (source, 1.3.4): *Music → gear icon → Scan options → Rescan whole
  library* ("Scan music library" in 1.3.3); *Settings → System → About*.
  FEATURES.md says *Settings > Music*, which isn't there.
- **USB** (source): the identity in "Connecting" above, with no mode to
  choose. So the firmwares can't be told apart.
- **Only seen on the R1, assumed here:** the restart before the player reads
  changed files (Sonix issue 129), and how long *Detect changes* takes.

**No install button** (decided 2026-12-27): the player doesn't check that an
update is meant for it (Sonix's README), HiBy's own R3 Pro II file has no
known checksum, and the install can't be tested here. Owners follow Sonix's
page. Look again once an owner confirms the install and the way back, and
HiBy's file has a checksum.

## Maker's documents (re-read 2026-12-07)

HiBy's online guides are its user manuals (each page is titled "User
Manual"); this note was built from them, so the pass re-read them against
the definitions:
https://guide.hiby.com/en/docs/products/audio_player/hiby_r3ii_2025/guide ,
…/hiby_r3proii/guide , …/hiby_r3ii/guide (2023, for the USB difference),
the X1600E FAQ (https://guide.hiby.com/en/docs/question/audio_player/x1600_r)
and HiBy's MassStorage guide (https://guide.hiby.com/en/docs/guides/usb/massstorage).
No PDF manual was found for the R3 II (2025) or R3 Pro II.

- **USB:** corrected (see Connecting): working mode Device only.
- **Formats:** spec pages list all five, and FLAC. FLAC added to
  `playableFormats` (the maintainer, 2026-12-07), so Convert can make FLAC.
- **Covers:** png, jpg, jpeg, bmp; embedded and external; "in principle"
  no more than 1024×1024 (guides). Order as in Covers above, corrected.
  The definitions' 500 px `cover.jpg` is within both the guide's and the
  FAQ's limits. A `folder.jpg` already in an album folder would win over
  QueueSync's `cover.jpg` (guides' order).
- **Library:** *Update database* by hand, or *Music update mode*
  Automatic (rescans when a card is inserted or USB is plugged in). Matches
  the definitions' library step.
- **Playlists:** the FAQ's rules (`playlist_data`, `.m3u`/`.m3u8`,
  UTF-8 with BOM recommended, relative paths recommended, `a:\` absolute
  paths) match the definitions. The R3 II (2025) guide says nothing about
  playlists.
- **Audiobooks, podcasts:** no mode in either guide; E-books are `.txt`.
  Off, unchanged.
- **USB identity:** no HiBy document gives one; the R3 Pro II's still
  comes only from Sonix's source.

## The X1600E family base (#168)

The R3 II (2025), the R3 Pro II and the R1 share a family base,
`PlayerDefinitions/bases/hiby-os-x1600e.json`, on the word of HiBy's
X1600E FAQ, which covers all three. It holds only the values all three
already had: music formats and folder, the `playlist_data` playlist
format, covers, storage, the stock firmware's feature-fact kinds, covers
note and reserved items, and the card reader note. Everything else is in
each player's own file, including what only the two R3s share (relative
playlist paths, the library scan and version steps, `reservedRootNames`).
A device report from one of them changes only its own file; a fact moves
into the base only when the FAQ or reports from two of them show it holds
for the family.

## Open questions for a device check

1. USB vendor:product ID and product string for R2 II, R3 II (2023) and
   R3 II (2025); confirm R3 Pro II's `32bb:0101` "R3 Pro II" on stock.
2. Do R2 II and R3 II (2023) read `.m3u` from `playlist_data` with the
   R1's format? Relative paths from `playlist_data`, or same folder only?
3. Forward slashes; automatic load vs *Load playlist*.
4. Track limit on the X1000E models.
5. ALAC and AAC `.m4a` play on each (spec says yes).
6. Do `._` files show as songs? Which folders does the player create?
7. Does an R3 II (2025) before V1.1 mount on a Mac at all?

## Not read

The R3 II (2023) spec page; HiBy firmware pages for R2 II, R3 II (2023)
and R3 Pro II (empty when fetched); Head-Fi thread pages (security check);
Reddit (no hits); the R2 II PDF manual (Headphone Zone, a download);
Headfonics and Notebookcheck reviews.
