# Older stock-firmware iPods (no database checksum): research for their player definitions

Researched 2026-12-05. For "iPod database sync" (#16).

Scope: iPod 1G to 4G (scroll wheel, touch wheel, click wheel), iPod photo
/ colour display, iPod mini 1G/2G, iPod video 5G / 5.5G, iPod nano 1G/2G,
all on **Apple's own firmware**. These are out of production. Brian wants
to know what supporting them would take. Rockbox on the 5G is a separate
note (ROCKBOX_IPOD_VIDEO.md); only its USB IDs are reused here.

Each fact is labelled:

- **Apple**: Apple's own support pages and spec sheets (many archived).
- **Users**: forums, wikis, reviews.
- **Source code**: named open-source project (libgpod, iOpenPod, Rockbox).
- **Unknown**: nothing found; it goes on the device checklist.

The iPod's database is a **binary file that the player's firmware reads**;
the player does not scan folders. So "syncing" means writing music files
*and* rewriting that database. That is the whole difference from every
other QueueSync player.

## 1. The players in one paragraph

All run Apple's closed iPod OS on a PortalPlayer (1G to 5G, photo, mini)
or Samsung / PortalPlayer flash chip (nano). Storage: 1G to 4G, photo and
5G use a 1.8" hard drive (**Apple**: 5 to 80 GB); the mini uses a 1" 4 or
6 GB Microdrive; the nano 1G/2G uses flash (1 to 4 GB, then 2 to 8 GB).
No card slots on any of them. Released 2001 (1G) to 2006 (nano 2G, 5.5G).
**Still in production? No.** Apple dropped them between 2005 and 2007 (the
5.5G was last sold 2007-09-05, **Users**/EveryMac). Prices then: US$249
and US$349 for the 5.5G (**Users**/EveryMac). Popularity: they were the
best-selling music players ever (about 450 million iPods in total,
**Users**/Wikipedia, no per-model split). Today the demand is retro and
hobby: forum threads, flash-mod kits, Rockbox. Many units have dead
batteries or failing hard drives. **Unknown:** how many Mac users still
sync one with a modern Mac.

| Model | Released | Storage | Data port to the Mac (Users/Wikipedia) | Screen |
|---|---|---|---|---|
| 1G | Nov 2001 | 5, 10 GB | FireWire only | mono |
| 2G | Aug 2002 | 10, 20 GB | FireWire only | mono |
| 3G | May 2003 | 10 to 40 GB | FireWire; USB only via a dock cable for syncing | mono |
| 4G (click wheel) | Jul 2004 | 20, 40 GB | FireWire or USB | mono |
| photo / colour | Oct 2004 / Jun 2005 | 20 to 60 GB | FireWire or USB | colour 220x176 |
| mini 1G/2G | Feb 2004 / Feb 2005 | 4, 6 GB | USB or FireWire | mono |
| nano 1G | Sep 2005 | 1, 2, 4 GB | USB (FireWire charge only) | colour 176x132 |
| nano 2G | Sep 2006 | 2, 4, 8 GB | USB (FireWire charge only) | colour 176x132 |
| video 5G | Oct 2005 | 30, 60 GB | USB (FireWire charge only) | colour 320x240 |
| video 5.5G | Sep 2006 | 30, 80 GB | USB (FireWire charge only) | colour 320x240 |

Note: **1G, 2G (and for syncing the 3G) are FireWire-era**. A current Mac
has no FireWire port, so these need a Thunderbolt-to-FireWire adapter
chain and a FireWire cable. QueueSync can't help with that. Realistic
targets are the 4G and everything newer (USB). (Screen sizes for the
photo and nano: from libgpod's full-screen photo formats below.)

## 2. Connecting to a Mac

### Disk mode, mass storage, no MTP
- **Apple/Users:** there is no MTP. The iPod is a block device (USB or
  FireWire mass storage). It appears as a drive when it's connected and
  "Enable disk use" is on, or when it's put into **disk mode** by hand.
- **Apple (archived):** "Enable disk use" is a setting in iTunes' / the
  Apple Devices app's iPod summary page. It is off by default for Mac
  users that sync "automatically". **Unknown:** whether macOS mounts an
  iPod with disk use off. Old Macs did mount it; check on a device.
- **Users:** manual disk mode on click-wheel models: reset (Menu + Select
  about 6 s), then hold Select + Play as the Apple logo appears (4G,
  photo and later); reports for others vary (Previous + Next on older
  ones). Not confirmed from Apple's own text for each model.
- **Source code (Rockbox):** an iPod video in Apple's disk mode shows
  vendor `0x05AC`, product `0x1209`, manufacturer "Apple Inc."
  (ROCKBOX_IPOD_VIDEO.md). The same IDs are Rockbox's, so recognition
  must also check the manufacturer string.

### USB IDs (vendor `0x05AC`, Apple)
Only the product ID per model; all found in one user wiki
(wiki.yuo.be dop:ipod_pids, last edited 2014) and the podkit docs. Nobody
posted a full `system_profiler` dump for these models.

| Model | Product ID | Source |
|---|---|---|
| iPod 3G | `0x1201` | Users (wiki) |
| iPod 4G (mono) | `0x1203` | Users (wiki) |
| iPod 4G photo / colour | `0x1204` | Users (wiki) |
| iPod mini | `0x1205` | Users (wiki) |
| iPod nano 1G | `0x120A` | Users (wiki) |
| iPod video 5G / 5.5G | `0x1209` | Users (wiki), Source code (Rockbox, podkit) |
| iPod nano 2G | `0x1260` | Users (wiki) |
| iPod 1G / 2G | none: FireWire only | n/a |

- Disagreement: that wiki puts nano 4G at `0x1263`, podkit puts the 7G
  classic there. Not our models; flagged only so nobody trusts the wiki
  blindly.
- **Unknown:** whether `0x1207` / `0x1202` etc. are used (an unrelated
  search found no entry). **Unknown:** whether the 5.5G uses the same
  `0x1209` as the 5G (Rockbox's one `ipodvideo` build covers both).
- **Unknown (all models): manufacturer, product and serial strings,
  SCSI vendor/product strings.** The USB serial is believed to be the
  iPod's FireWire GUID (see section 3, **Unknown** until a dump). The
  SCSI strings are the drive's own model name for Rockbox; for Apple's
  firmware the strings are **Unknown**. A flash-mod board (iFlash) reports
  its own names. Recognise by IDs plus manufacturer "Apple Inc." only.

### File systems and partitions
- **Users:** two formats. A Mac-formatted iPod uses an **Apple Partition
  Map** (a small firmware partition plus the data partition) with **HFS+
  (journaled or not)**. A Windows-formatted iPod uses **FAT32** on a **Master
  Boot Record** disk with a hidden firmware partition. Rockbox needs the
  Windows (FAT32) one (**Source code**, Rockbox, ROCKBOX_IPOD_VIDEO.md).
- **Users:** Apple firmware reads both. iTunes' "Restore" formats it for
  whichever OS you restore from; on a Mac that gives HFS+. Windows can't
  read HFS+.
- **Source code (Rockbox):** a Windows-formatted 5G has FAT32 with
  **2048-byte sectors** and a firmware partition of about 80 to 130 MB.
  Same note: the firmware partition must never be erased.
- **Danger for QueueSync:** the existing "other partitions: erase the
  disk" advice would destroy the iPod's firmware. An iPod definition needs
  the `keepsFirmwarePartition` idea already proposed for Rockbox
  (ROCKBOX_IPOD_VIDEO.md).
- **Unknown:** the volume name (iPod name set in iTunes; FAT limits it to
  11 characters), whether macOS mounts the HFS+ one read-write (yes in
  practice for old Macs; **Unknown** for current macOS), diskutil output,
  Mac "journaling" state (a dirty journal makes macOS mount read-only).
- **Users:** one drive on the Mac for all of these models; no card.

## 3. Folder layout (iPod_Control)

Everything sits under `iPod_Control` at the volume root (**Source code**,
libgpod docs and podkit docs). Hidden on Windows-formatted iPods.

| Path | What | Source |
|---|---|---|
| `iPod_Control/iTunes/iTunesDB` | the track and playlist database | libgpod, podkit |
| `iPod_Control/iTunes/Play Counts` | plays since last sync, written by the iPod | libgpod |
| `iPod_Control/iTunes/OTGPlaylistInfo` (and `_1`, `_2`, ...) | "On-The-Go" playlists made on the iPod | libgpod |
| `iPod_Control/iTunes/iTunesPrefs`, `iTunesShuffle` | prefs, shuffle state | podkit |
| `iPod_Control/iTunes/iTunesSD`, `iTunesStats` | iPod **shuffle** only (libgpod reads `iTunesStats` only for the shuffle) | libgpod |
| `iPod_Control/Music/F00` to `F49` | audio and video files (names like `ABCD.m4a`) | libgpod, podkit |
| `iPod_Control/Device/SysInfo` | model number text (`ModelNumStr: MA147`) | podkit |
| `iPod_Control/Device/SysInfoExtended` | XML with more device facts, written by iTunes | libgpod, podkit |
| `iPod_Control/Artwork/ArtworkDB` + `F1xxx_n.ithmb` | cover art | libgpod |
| `Photos/Photo Database` + `Photos/Thumbs/*.ithmb` | photos (see section 10) | libgpod |
| `Calendars`, `Contacts`, `Notes` | other iPod features | **Unknown** (not researched) |

- **Source code (libgpod):** music paths inside `iTunesDB` are
  colon-separated, e.g. `:iPod_Control:Music:F01:name.m4a`, and the
  firmware spreads files over the `Fxx` folders by (random-ish) name. The
  firmware doesn't care which folder as long as the database points at it.
- **Unknown:** how many `Fxx` folders each model uses (nano has fewer,
  likely F00 to F19), how many files per folder before the firmware
  struggles.
- **Never touch** (without rewriting the database): everything under
  `iPod_Control`, `Photos`, `Calendars`, `Contacts`, `Notes`. QueueSync's
  `reservedRootNames` should include them; the 5G Rockbox note already
  reserves `iPod_Control`.

## 4. Music

- **Apple (5G spec):** AAC 16 to 320 kbps, protected AAC (iTunes Store),
  MP3 16 to 320 kbps incl. VBR, Audible 2/3/4, **Apple Lossless, WAV,
  AIFF**. So the formats Apple Music gives (AAC, ALAC, MP3, WAV, AIFF)
  all play. No FLAC, OGG, Opus. Older models (1G to 3G): the Apple-doc
  list was not fetched. **Unknown** whether the 1G to 3G play ALAC (it
  came with iTunes 4.5 / 2004 firmware: **Unknown**, check) and AIFF.
- **Source code (libgpod):** the database stores a "filetype" and a
  media-type flag for audio (see section 7); the player decides by file
  extension and content, so wrong flags mean "won't play".
- **Tags:** the firmware does not read file tags. It uses what the
  database says: title, artist, album, album artist, genre, composer,
  disc number and count, track number and count, year, rating, comment,
  compilation flag, sort fields (sort artist, title, album, album artist,
  composer) (**Source code**, libgpod `itdb.h`). So the Mac side must put
  every tag into the database.
- **Browse:** only by database: Playlists, Artists, Albums, Songs,
  Genres, Composers, Audiobooks, Podcasts.
- **Library scan:** none. A track the database doesn't list is invisible.
  The firmware does not rebuild the database from the folder.
- **Gapless:** the track record holds pregap, sample count, postgap and a
  gapless flag (**Source code**, libgpod). Whether the 4G to 5G
  firmware plays gapless at all: **Unknown**.
- **Unknown:** file path length limit, characters it can't show (the
  database stores UTF-16 strings, so most are fine).

## 5. Playlists

- **Source code (libgpod):** playlists are rows in the database
  (`mhyp` containers holding `mhip` items), not `.m3u` files. The iPod
  ignores `.m3u`. Playlists are always manual from the Mac's side.
- Special playlists in the database: the master "all tracks" playlist
  (first one, always present), the **Podcasts** playlist (its own section),
  smart playlists (a section holding rules the iPod evaluates on the
  device, **Unknown** per model).
- **On-The-Go playlists:** the iPod lets the user build one on the
  device; it saves `OTGPlaylistInfo` (index list) and a Mac reads it after
  a sync (**Source code**, libgpod: each file becomes a playlist
  "OTG Playlist N"; file header `mhpo` plus 4-byte track indexes, indexes
  into the track list as it was at the last sync).
- **Unknown:** the maximum number of playlists, tracks per playlist.

## 6. Album art

- **Source code (libgpod):** cover art is separate: an `ArtworkDB`
  (index) plus `.ithmb` files with raw pixel data. Not embedded in the
  audio file's tags once on the iPod. Each track points at an artwork ID.
- Per generation (libgpod `ithumb_formats`; all little-endian RGB565
  unless said; sizes are width x height):

| Model | Cover art (format id: size) | Photo / full screen |
|---|---|---|
| iPod 1G to 4G (mono) | none: no artwork formats | none |
| iPod photo / colour | 1017: 56x56, 1016: 140x140 | 1009: 42x30, 1015: 130x88, 1013: 220x176 (RGB565 big-endian rotated), 1019: 720x480 (UYVY, TV out) |
| iPod mini | none defined | none |
| iPod nano 1G/2G | 1031: 42x42, 1027: 100x100 | 1032: 42x37, 1023: 176x132 (big-endian) |
| iPod video 5G/5.5G | 1028: 100x100, 1029: 200x200 | 1036: 50x41, 1015: 130x88, 1024: 320x240, 1019: 720x480 (UYVY, TV out) |

- **Source code (libgpod):** it resizes any JPEG/PNG input to each
  size. Writer notes: each `.ithmb` file is capped at 256 MB (libgpod cut
  that from 500 MB because the iPod's interface got slow). Needs
  `SysInfo` and an `Artwork` folder to exist first.
- A disagreement to know: podkit's page lists 1055/1060 JPEG sizes under
  "iPod Classic", which is the 6G/7G (not these models); the libgpod
  table above is the one that matches the no-checksum models.
- **Unknown:** whether the 4G mono, mini and nano-less models can show
  art at all (libgpod defines none for them: they can't). Whether the
  5.5G firmware uses a different list than the 5G (libgpod: same one
  family `VIDEO_1` / `VIDEO_2`, same formats).
- Art needs the iPod's generation to be known, which comes from `SysInfo`
  `ModelNumStr` (below). Without it, no art can be written.

## 7. Audiobooks, podcasts, media-type flags

- **Source code (libgpod `itdb.h`):** the track's media type is a bit
  field: audio `0x01`, movie `0x02`, podcast `0x04`, audiobook `0x08`,
  music video `0x20`, TV show `0x40` (later: ringtone `0x4000`, etc. not
  for these models). Video podcast = movie + podcast (`0x06`). Legacy
  type bytes: AAC 0/0, MP3 1/1, WAV 2/2, ALAC 4/4 (podkit).
- **Audiobooks:** a track with the audiobook bit plays in the
  Audiobooks menu. **Source code (libgpod):** `bookmark_time` is the
  start position in **milliseconds**, and a `remember_playback_position`
  flag makes the iPod save its place; audiobooks always remember.
  Bookmark is stored in the track's database record and, after listening
  on the iPod, in the **`Play Counts` file** (see section 11). So the Mac
  can read a resume position back, and can write one.
- **Podcasts:** the podcast bit puts the track in the Podcasts menu, in
  its own playlist section. `mark_unplayed` is `0x02` for a not-yet-played
  episode and `0x01` once played (**Source code**, libgpod).
- **Unknown:** whether `.m4b` chapters work, whether Audible `.aa` is
  needed (Apple lists Audible 2 to 4 for the 5G), playback speed (the
  5G has a setting, others: **Unknown**).

## 8. Video (5G and 5.5G only)

- **Apple (5G spec page, archived):** H.264 up to 768 kbps, 320x240,
  30 fps, Baseline up to level 1.3; MPEG-4 up to 2.5 Mbps, 480x480,
  30 fps, Simple Profile; audio AAC-LC up to 160 kbps, 48 kHz stereo.
  Containers `.m4v`, `.mp4`, `.mov`.
- **Users (EveryMac, 5.5G "enhanced"):** H.264 up to 1.5 Mbps, 640x480,
  30 fps, Baseline Low-Complexity; the 320x240 H.264 above also; MPEG-4
  up to 2.5 Mbps, 640x480. The screen is 320x240, so bigger video is
  scaled down.
- Everything else (the mono 1G to 4G, photo, mini, nano): **no video**.
  The photo/colour model can output slideshow to TV but plays no video.
- Files go in `iPod_Control/Music/Fxx` like audio, with the movie
  or music-video or TV-show media-type bit in the database. **Unknown:**
  subtitles (probably none), chapter support, the `iTunesDB` sort rules
  for video (they live in separate Movies / Music Videos / TV Shows
  menus, chosen by media type).
- QueueSync would need to transcode Apple TV video (usually bigger
  H.264) down to these limits: **Unknown** tool; out of scope today.

## 9. Photos

- **Apple:** colour-screen models (photo, nano 1G/2G, 5G/5.5G) show
  photos: JPEG, BMP, GIF, TIFF, PNG, and PSD from a Mac; up to 25,000
  photos (5G). The 4G mono and mini have no photo viewer.
- **Source code (libgpod):** a separate `Photos/Photo Database` plus
  thumbnail files in `Photos/Thumbs`. It holds one "Photo Library" album
  (first) and normal albums; photo IDs start at `0x40`. Writing a photo
  means creating thumbnails in each ithmb size above. Full-resolution
  copies: libgpod doesn't say (**Unknown**).
- QueueSync syncs Apple Photos, so this would be a feature of its own.

## 10. Hardware identity files

- **Source code (libgpod):** `SysInfo` is plain text. libgpod needs the
  line `ModelNumStr` with the model number (e.g. `MA147`, a leading
  letter is dropped and the rest looked up). The model number gives the
  generation, which gives art sizes. iTunes writes `SysInfoExtended` (XML
  plist), which libgpod uses first when present.
- **FirewireGuid:** a 16-hex-digit device ID. These models need **no**
  checksum, so it isn't needed to make the database valid (the newer
  nano 3G+, classic, touch need it). The USB serial number is the GUID.
  It identifies a particular iPod (e.g. to remember it across syncs).
- **Source code (libgpod):** checksum type per generation: none for iPod
  1G to 4G, photo, mini, nano 1G/2G, video 5G/5.5G. Newer: HASH58 (classic,
  nano 3/4), HASH72 (nano 5), HASHAB (nano 6). So these models are the
  easy ones: write the database, no signing.
- **Unknown:** what happens when `SysInfo` is missing on a fresh or
  Windows-restored iPod (iTunes creates it on first use). A Mac app
  could create it from the model number (podkit's docs do exactly this
  by hand).

## 11. Play counts back to the Mac

- **Source code (libgpod):** the iPod writes plays, skips, ratings and
  bookmarks into `iPod_Control/iTunes/Play Counts` while the user
  listens. Header tag `mhdp`, then header length, entry length, entry
  count. One entry per track in the **order of the tracks in the
  database at last sync**: play count, last played time (Mac epoch
  seconds), bookmark time, rating, and (longer entries) skip count and
  last skipped time. libgpod also reads a `PlayCounts.plist` variant
  (newer devices) and `iTunesStats` (shuffle).
- After reading, libgpod merges the numbers into each track
  (rating change applied, the "unplayed" flag cleared if played) and
  then **deletes or renames the file** (code and comment disagree on
  `Play Counts.bak`). Do that or the counts add twice.
- **Constraint:** the entries are positional, so the Mac must read the
  file against the **same database it last wrote**. Read first, then
  rewrite the database.
- Rating in the database: stars x 20 (**Source code**, libgpod).
- **Unknown:** whether QueueSync wants to write back to Apple Music (needs
  a Music/TV scripting or library API; out of scope for #16 until
  decided).

## 12. Firmware

- **Apple (archived pages):** updates came through iTunes ("iPod Updater"
  on Mac). Each model has its last version; none still released. How to
  read the version: Settings > About on the iPod.
- **Users:** iPods tolerate not-updated firmware; the database format
  doesn't change inside these generations (`iTunesDB` version `0x13` is
  what libgpod writes by default; **Source code**, libgpod mentions
  versions `0x0b` to `0x13`).
- **Unknown:** minimum firmware per feature (e.g. the 4G needed an
  update for ALAC / podcasts).
- **Custom firmware:** **Rockbox** supports the 1G to 4G, photo, mini,
  video 5G and nano 1G (nano 2G experimental, **Users**: not re-checked
  here). Rockbox ignores the database and reads folders, so a Rockbox
  iPod is another QueueSync player (the 5G one is in ROCKBOX_IPOD_VIDEO.md).
  Popularity: **Users**: large hobby community. Not part of this note.

## 13. What this means for QueueSync

- These iPods **need a new kind of "player"**: a database-writing sync
  engine, not a folder copy. The player definition JSON can only say
  "database: iTunesDB, generation, art formats, checksum: none"; the
  engine is code.
- **Content kinds on/off by model:** music on for all; video on for 5G
  and 5.5G; photos on for photo, nano 1G/2G, 5G/5.5G; audiobooks and
  podcasts on for all with a click wheel (4G and later; **Unknown** for
  1G to 3G); playlists via the database; covers off for 1G to 4G and mini.
- **Recognition:** USB vendor `0x05AC` plus the product ID table above plus
  manufacturer "Apple Inc."; or the presence of `iPod_Control`. The
  nano 1G (`0x120A`) and nano 2G (`0x1260`) have their own IDs, so
  definitions per ID are possible. 5G and 5.5G share `0x1209`, so tell
  them apart by `SysInfo` `ModelNumStr` or the 4-model list below.
- **Partitions:** keep the firmware partition; never advise "erase the
  disk". Handle HFS+ and FAT32 volumes both.
- **Sibling definitions:** one engine, several generation definitions:
  (a) mono 4G, mini, no art; (b) photo, nano 1G/2G (art, photos), (c) video
  5G/5.5G (art, photos, video). Same Rockbox-iPod note covers the
  Rockbox side of the same hardware.
- **Models with no checksum** share one writer; a later checksum-bearing
  nano 3G+/classic would reuse most of it but need extra signing.

## 14. Device checklist (to check on real iPods)

- `system_profiler SPUSBHostDataType` in disk mode and in normal mode:
  vendor/product IDs, manufacturer, product and **serial** strings for each model
  (4G, photo, mini, nano 1G, nano 2G, 5G, 5.5G).
- `ioreg -r -c IOMedia -l` / `diskutil list` / `diskutil info`: SCSI
  vendor and product strings, partition scheme (Apple Partition Map or
  MBR), partitions, file system (HFS+ or FAT32), volume name, journal
  state, whether macOS mounts it read-write.
- Whether macOS mounts with "Enable disk use" off.
- Whether the volume name matches the iPod name.
- `iPod_Control` listing: number of `Fxx` folders per model; does the
  nano use fewer; any `Calendars`, `Contacts`, `Notes`.
- `SysInfo` contents on a Mac-restored and a Windows-restored iPod;
  `SysInfoExtended` present?
- Does an iPod with a fresh restore have an empty `iTunesDB`? Which
  `iTunesDB` version number?
- Play a few tracks, then read `Play Counts`; check entry layout and
  order; check the OTG playlist file layout.
- Rating, skip and bookmark fields written by the 4G and the 5.5G.
- ALAC, AIFF and WAV on 1G to 3G; gapless on each model; podcast and
  audiobook resume (`.m4b` from Apple Books).
- Video: do 5G (320x240 H.264) and 5.5G (640x480) play the transcodes?
- Maximum tracks, playlists, files per `Fxx` folder before problems.
- Does a Mac-written database make the iPod show "No Music" if one byte
  is wrong (podkit warns that corruption causes that)?
- Eject behaviour: does macOS eject then the iPod reboot/reload the
  database (it does on Apple firmware: **Unknown** how long).
- Rockbox-installed iPods in Apple disk mode: recognised wrongly?

## 15. Open-source references and licences

| Project | What it is | Licence | State |
|---|---|---|---|
| **libgpod** | C library to read/write iTunesDB, ArtworkDB, Play Counts, photos. The reference. | **LGPL-2.1-or-later** (Guix, Alpine) | Last release 0.8.3 (about 2013). Debian lists it orphaned. No upstream activity found; mirror repos only. |
| **gtkpod** | GTK iPod manager built on libgpod | **GPL-2.0-or-later** (Wikipedia) | Last release 2.1.5 (2015-06). Fedora still ships it. |
| **Rhythmbox** (iPod plugin) | Linux player, uses libgpod | GPL | Plugin still in source; Debian proposed disabling it because libgpod is orphaned. |
| **Strawberry** | Qt player; optional libgpod support | GPL-3 | Optional; release builds may lack libgpod; a modernising fork "strawberry-libgpod" exists. macOS release had no iPod support (forum). |
| **iOpenPod** (TheRealSavi) | Python/PyQt6 app; its **own** iTunesDB/ArtworkDB reader and writer (not libgpod), on Windows/macOS/Linux | **GPL-3.0-or-later** on its GitHub README and PyPI (one listing said MIT: disagreement) | Active (about 363 commits, young project). Targets iPod 1G to 5.5G, mini, nano 1G to 7G, classic 6/7. |
| **podkit** (jvgomg) | CLI sync tool using libgpod, with docs | **Unknown** (not checked) | Active docs; writes via libgpod bindings. |
| **iTunesDB-Parser** (raleighlittles) etc., **hachoir** itunesdb parser, Java **iTunesDBParser**, **mypod** | read-only parsers | various | Old or one-off. |
| **iPodLinux wiki** (ITunesDB, ArtworkDB pages) | The original reverse-engineering documentation | wiki | Site's TLS certificate was wrong when fetched on 2026-12-05 (served `tech-a.pro`); page text not read. |

### Licence implications (written for a closed-source QueueSync)
**Update:** QueueSync is now GPL-3.0
([#170](https://github.com/PaleoLabs/QueueSync/issues/170)). LGPL code
such as libgpod can be used without the dynamic-linking workaround, and
GPL code can be used if its licence is compatible with GPL-3.0 (GPL-3,
or GPL-2 "or later"), keeping its notices; GPL-2-only code still can't.
**Unknown:** each project's exact licence terms; not legal advice. Stock
iPod firmware support was dropped anyway. The original analysis, kept as
written:

- **libgpod (LGPL-2.1+)** can be linked from closed code only if the user
  can replace it: **dynamic linking** (a shared `.dylib` shipped in the
  app bundle, the user can swap it) plus giving the LGPL text, a notice
  and the library's source. Static linking would force you to ship object
  files so users can relink. It also calls GLib (LGPL) and libplist /
  sqlite as needed. Mac App Store sandboxing and code signing make
  "user can swap the dylib" awkward. **Unknown:** legal view; this is not
  legal advice.
- **gtkpod, Rhythmbox, iOpenPod, Strawberry (GPL):** no code, no
  translated code, from these into a closed app. Reading them for facts
  (field offsets) is fine; copying structure line by line is not.
- **Clean-room route:** write the iTunesDB/ArtworkDB/PlayCounts engine in
  Swift from format documentation (iPodLinux wiki, published byte
  tables) and test against files libgpod writes. QueueSync already
  follows "facts, not code" for Rockbox.
- QueueSync's earlier decision (Q2 Sync stays GPL on GitHub; QueueSync a
  later closed fork; no contributed code into it) meant any GPL helper
  would have to live in Q2 Sync only. Superseded: QueueSync is GPL-3.0.

## 16. Effort for QueueSync

Pieces to build (all new code unless noted; sizes are rough, for one
person who already knows the QueueSync codebase):

| # | Piece | Size | Notes |
|---|---|---|---|
| 1 | **iTunesDB reader** (mhbd, mhsd, mhlt, mhit, mhlp, mhyp, mhip, mhod, little-endian) | M (about 1 week) | Must tolerate unknown fields and keep them (round trip). |
| 2 | **iTunesDB writer**, new database from scratch + merge into existing | L (1 to 2 weeks) | Header versions, string types (UTF-16), alignment, ID assignment. Riskiest part: one wrong length makes the iPod say "No Music". |
| 3 | **File placement**: copy into `iPod_Control/Music/Fxx`, name them, update database, delete removed ones | S | Builds on the existing copy engine; paths are colon-separated. |
| 4 | **Metadata mapping** from Apple Music / local files: tags, sort fields, ratings (x20), gapless pregap/postgap, compilation, album artist, disc | M | Needs a tag/duration/sample-count reader. |
| 5 | **Playlists** as database playlists, incl. Podcasts section | M | New concept: not m3u files. |
| 6 | **Play Counts / OTG read-back** (and bookmark) | M | Read before writing; delete after merge. Needs a decision on where to put the numbers on the Mac (Apple Music can't be written easily). |
| 7 | **Artwork**: ArtworkDB + ithmb writer; RGB565 / UYVY conversion; per-generation format table | L (1 to 2 weeks) | Table is in section 6; libgpod caps `.ithmb` at 256 MB. |
| 8 | **SysInfo / model detection**: read `ModelNumStr`, USB ID, create SysInfo when missing | S | A model table is a data file (player JSON). |
| 9 | **Recognition**: USB IDs + manufacturer; the iPod partition guard (never erase the firmware partition) | S | HFS+ and FAT32 handling; macOS read-only on dirty-journal HFS+ is a risk. |
| 10 | **Podcast / audiobook flags and bookmark** | S to M | Cheap once the writer exists. |
| 11 | **Video** (5G/5.5G): transcode to 320x240 or 640x480 H.264 Baseline, media-type flags | L | Needs an encoder (AVFoundation or ffmpeg-style); QueueSync doesn't transcode today. |
| 12 | **Photos**: Photo Database, thumbnails in 4 to 6 sizes | M to L | A separate database; can wait. |
| 13 | **Tests**: a corpus of real iPodDB files from each model, plus round-trip tests; device testing | M | Needs physical iPods of each class. |
| 14 | **UI/definition work**: a "database" player kind in the catalog, new sync-mode concept ("builds a database" vs "copies folders"), a pre-eject warning | M | Touches the core player model, which assumes folders. |

- **Minimum useful version**: 1 to 3, 8, 9 (music-only, no art): about
  3 to 4 weeks. With art (7) and play counts (6): about 6 to 8 weeks.
  Full set with video and photos: roughly 3 months, plus device time.
- **Risks:**
  - The database writer is brittle; the only fix for a bad write is an
    iTunes Restore, which erases the iPod. Needs backup-before-write and
    a "restore my previous database" step (podkit offers reset).
  - No spec from Apple. The reference docs (iPodLinux wiki) were not
    reachable; libgpod source is the practical spec and is LGPL.
  - **Hardware**: 1G/2G (FireWire) can't be reached from a modern Mac
    without adapters; HDD iPods are failing; testing needs several
    physical units (Brian has two 5.5Gs, **Users**/Rockbox note).
  - **Market**: small and shrinking; these are retro or flash-mod
    iPods. Rockbox on the same hardware needs no database at all and is
    already planned (#52). iOpenPod already exists as a free tool for the
    same job.
  - Apple's support: current macOS no longer has iTunes; Finder handles
    "Restore" for iPods. macOS HFS+ behaviour with old iPods: **Unknown**.
  - Licence: if QueueSync goes closed, libgpod needs the LGPL
    dynamic-link route; or a clean-room Swift engine (cost: items 1 to 2
    become "L" not "M").
- **Suggestion (for Brian to decide):** start with the 5G/5.5G, music
  only, no art, no checksum (his own units), clean-room Swift writer
  tested against libgpod output; add art, play counts, video later.

## 17. Sources

- https://jvgomg.github.io/podkit/devices/ipod-internals
- https://jvgomg.github.io/podkit/user-guide/devices/formatting
- https://raw.githubusercontent.com/fadingred/libgpod/master/src/itdb_device.c
- https://raw.githubusercontent.com/fadingred/libgpod/master/src/itdb_itunesdb.c
- https://raw.githubusercontent.com/fadingred/libgpod/master/src/itdb.h
- https://raw.githubusercontent.com/fadingred/libgpod/master/src/itdb_photoalbum.c
- https://github.com/gtkpod/libgpod
- https://sourceforge.net/p/gtkpod/news
- https://packages.guix.gnu.org/packages/libgpod
- https://wikipedia.com/wiki/Gtkpod
- https://github.com/TheRealSavi/iOpenPod
- https://pypi.org/project/iopenpod
- https://wiki.yuo.be/dop:ipod_pids
- https://support.apple.com/111923
- https://everymac.com/systems/apple/ipod/specs/ipod-5th-generation-enhanced-specs.html
- https://en.wikipedia.org/wiki/IPod
- https://salsa.debian.org/gnome-team/rhythmbox/-/merge_requests/2
- https://forum.strawberrymusicplayer.org/post/943
- https://github.com/strawberrymusicplayer/strawberry-libgpod
- http://www.ipodlinux.org/ITunesDB (unreachable: wrong TLS certificate)
- /Users/brian/XCode/QueueSync/docs/research/ROCKBOX_IPOD_VIDEO.md
