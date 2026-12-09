# Stock-firmware iPods with database checksums or special databases: research for their player definitions

Researched 2026-12-05. For "iPod database sync" (#16).

Scope: iPod classic 6G / 6.5G / 7G, iPod nano 3G to 7G, iPod shuffle 1G to 4G,
all on **Apple's own firmware**, plus a short note on why the iPod touch is out.
All are out of production. Brian wants to know what supporting them would take.

The older iPods with no checksum (1G to 5.5G, mini, nano 1G/2G) are in
**IPOD_STOCK_OLDER.md**. This note does **not** repeat that note's general
facts. Read it first. These still hold here and are only referenced:
the iPod is a database device (the firmware never scans folders), mass storage
only (no MTP), disk mode, `iPod_Control` layout, `Play Counts` and OTG files,
media-type flags, bookmark and rating fields, and the "never erase the
firmware partition" rule.

Each fact is labelled:

- **Apple**: Apple's support pages and archived spec sheets.
- **Users**: forums, wikis, reviews, vendor pages of mods.
- **Source code**: a named open-source project (libgpod, podkit, iOpenPod, hashab).
- **Unknown**: nothing found; it goes on the device checklist.

## 1. The players in one paragraph

| Model | Released | Storage | Screen | Out of production |
|---|---|---|---|---|
| classic 6G (80/160 GB) | Sep 2007 | 1.8" hard drive | 2.5", 320x240 | Sold until 2014-09-09 (**Users**/Wikipedia) |
| classic 6.5G (120 GB, 2008) / 7G (160 GB, 2009) | Sep 2008 / Sep 2009 | 1.8" hard drive | same | same |
| nano 3G ("fat" nano) | Sep 2007 | 4, 8 GB flash | 2", 320x240 | Nano line ended 2017-07-27 (**Users**/Wikipedia) |
| nano 4G | Sep 2008 | 8, 16 GB flash | 2", 240x320 (portrait) | same |
| nano 5G | Sep 2009 | 8, 16 GB flash | 2.2", 240x376, camera, FM | same |
| nano 6G | Sep 2010 | 8, 16 GB flash | 1.55" touch, 240x240 | same |
| nano 7G | Oct 2012 | 16 GB flash | 2.5" touch, 432x240, Bluetooth, Lightning | same (a 2015 colour refresh existed) |
| shuffle 1G | Jan 2005 | 0.5, 1 GB | none | Shuffle line ended 2017-07-27 |
| shuffle 2G | Sep 2006 | 1, 2 GB | none | same |
| shuffle 3G | Mar 2009 | 2, 4 GB | none (VoiceOver) | same |
| shuffle 4G | Sep 2010 | 2 GB | none (VoiceOver, ring buttons) | same (2012 and 2015 colour refreshes) |

- Sources for dates and sizes: **Users** (Wikipedia iPod classic, nano,
  shuffle pages). Screen sizes for the nano 3G/4G: **Apple** (4G spec page)
  and Wikipedia. The 5G and 7G screen figures: Wikipedia only.
- **No card slot** on any of them. No SD card readers involved (except the
  iFlash mod in section 12).
- **Still in production? No**, for every model here.
- Prices at launch: classic 80/160 GB US$249 / US$349 (Wikipedia). Others:
  **Unknown**. Used market prices today: **Unknown** (not researched).
- Popularity: the classic is the most loved (head-fi has long modding
  threads; Rockbox and iFlash community). Nanos and shuffles are casual
  retro or gym use. **Unknown:** sales per model; no per-model split found.
- All of them need Finder (or the older iTunes) to sync with Apple's own
  tools. Apple's own pages say "Mac OS X v10.4.8+ / iTunes 7.4+" for the
  classic and iTunes 8+ for nano 4G (**Apple**, archived specs).

## 2. Connecting to a Mac

### Mass storage, no MTP
- **Source code (podkit docs, libgpod):** classic, nano 3G to 5G and
  shuffle 1G/2G are USB mass storage devices that libgpod writes to.
- **Apple (disk mode page):** disk mode is documented for the **nano 6G and
  7G** and for click/touch/scroll-wheel iPods. It is **not** supported on
  the shuffle or iPod touch. Key combos on that page:
  - classic and nano 3G to 5G (click wheel steps): Hold on/off, Menu +
    Select until the logo, then Select + Play/Pause.
  - nano 6G: reset with Sleep/Wake + Volume Down; at the logo hold Volume
    Up + Volume Down. nano 7G: reset with Sleep/Wake + Home; same step.
- **Unknown:** whether the nano 6G/7G appear as a disk in **normal** mode
  (Apple says disk mode exists; users report the 7G not showing up in
  Finder or Disk Utility after macOS Ventura and Sequoia updates, Apple
  Community threads). Treat 6G/7G as "may need disk mode".
- **Users (Wikipedia):** shuffle 1G plugs straight into USB; 2G uses a dock
  with a USB cable (headphone-jack USB); 3G/4G use a USB cable in the
  headphone jack. Shuffles are always **FAT32**, even when restored on a Mac.

### USB IDs (vendor `0x05AC`, Apple)
Sources: a user wiki (wiki.yuo.be dop:ipod_pids), The Apple Wiki sandbox
page list (via search result, page itself returned 403 to the fetcher),
oemdrivers.com and podkit docs. **No** `system_profiler` or `lsusb` dump
was found for any model here.

| Model | Product ID | Source | Notes |
|---|---|---|---|
| classic 6G / 6.5G | `0x1261` | Users (wiki, Apple Wiki, podkit) | |
| classic 7G | **Unknown** | | podkit says `0x1263`; Apple Wiki and the user wiki give `0x1263` to the nano 4G. Conflict. Classic 6G/6.5G/7G may all share `0x1261`: **Unknown** |
| nano 3G | `0x1262` | Users (wiki, Apple Wiki) | Rockbox note says `0x1261` is also seen for "video iPods": an older Linux bug lists only `0x1261`/`0x1262` as video iPods |
| nano 4G | `0x1263` | Users (wiki, Apple Wiki) | conflict with podkit (classic 7G) |
| nano 5G | `0x1265` | Users (wiki, Apple Wiki) | |
| nano 6G | `0x1266` (DFU `0x1232`) | Users (Apple Wiki, oemdrivers) | disk-mode ID **Unknown** |
| nano 7G | `0x1267` (DFU `0x1234`) | Users (Apple Wiki) | disk-mode ID **Unknown** |
| shuffle 1G | `0x1300` | Users (Apple Wiki, wiki) | |
| shuffle 2G | `0x1301` | Users (Apple Wiki, wiki) | |
| shuffle 3G | `0x1302` (DFU `0x1224`) | Users (Apple Wiki) | |
| shuffle 4G | `0x1303` (DFU `0x1233`) | Users (Apple Wiki, oemdrivers) | |
| iPod touch 2G | `0x1293` | Users (wiki) | iOS device, see section 11 |

- **Unknown (every model):** manufacturer, product and serial strings, and
  SCSI vendor/product strings. The USB serial is believed to be the iPod's
  FireWire GUID (**Source code**, libgpod README.SysInfo says to read the
  16-character serial with `lsusb -v` on Linux and prefix it `0x`).
  Recognise by ID + the `iPod_Control` folder, not by strings.
- IDs overlap with the older note's table (`0x1260` nano 2G, `0x1209` video);
  nothing collides.
- Disk mode and normal mode may differ in product ID. **Unknown.** Rockbox
  notes only one ID for the video iPod in disk mode.

### File systems and partitions
- **Users:** classic and nano 3G to 5G follow the older note: Mac restore
  gives **HFS+ on an Apple partition map**; Windows restore gives **FAT32 on
  MBR**. **Shuffle: always FAT32.**
- **Users (podkit, macOS mounting page):** an iFlash classic with a 2048-byte
  block size shows as **FAT32 `DOS_FAT_32`, volume name "IPOD"**.
  Standard iPod drives use 512-byte sectors (that page).
- **Unknown:** HFS+ journaling and read-write mounting on current macOS for
  each model. Shuffle partition layout. Volume names on a stock Mac restore.
- **Unknown:** nano 6G/7G file system and partition layout. (libgpod's
  sources and the podkit docs say nothing about it.)
- **Danger repeated:** never offer to "erase the disk". The classic and nano
  have a hidden firmware partition. A Disk Utility erase of a nano 7G left
  it with no firmware; the recovery was a Finder restore (Apple Community
  thread, **Users**). Shuffles: **Unknown** whether they have one.

## 3. Folder layout and database files

Base layout (`iPod_Control/iTunes`, `Music/Fxx`, `Device`, `Artwork`) is in
the older note. New or different here:

| Path | What | Source |
|---|---|---|
| `iPod_Control/iTunes/iTunesDB` | Track and playlist database. Classic, nano 3G, 4G: **plain iTunesDB + hash58 inside**. | libgpod |
| `iPod_Control/iTunes/iTunesCDB` | Compressed iTunesDB. **nano 5G**, nano 6G/7G (hashAB at offset `0xAB` in it) | libgpod README.overview, hashab README |
| `iPod_Control/iTunes/iTunes Library.itlp/` with `Locations.itdb` etc. and `Locations.itdb.cbk` | **SQLite** databases plus a checksum file; nano 5G (and iOS 3.x) | libgpod README.overview, libgpod mailing list |
| `iPod_Control/iTunes/iTunesSD` | Shuffle database ("shadow DB", binary) | libgpod, ipodshuffle, libs4g |
| `iPod_Control/iTunes/iTunesStats` | Shuffle play counts | libgpod |
| `iPod_Control/Device/SysInfo`, `SysInfoExtended` | Device facts. `SysInfoExtended` gives libgpod the **FirewireGuid** and, for the nano 5G, the post-process SQL | libgpod README.SysInfo, README.overview |
| `iPod_Control/Device/HashInfo` (nano 5G only) | Created by libgpod from an existing iTunes-written DB | libgpod README.overview |

- **Source code (libgpod README.overview), table of what each needs:**

| Device | SysInfoExtended | hash58 | hash72 | SQLite | iTunesCDB |
|---|---|---|---|---|---|
| classic, nano 3G, 4G | yes | yes | no | no | no |
| nano 5G | yes | yes | yes | yes | yes |
| nano 6G / 7G | (not in that table) | no | no | **Unknown** | yes, with hashAB |
| shuffle 1G, 2G | no | no | no | no | no (iTunesSD) |
| shuffle 3G, 4G | **Unknown** | **Unknown** | no | no | no (iTunesSD) |

- **Never touch** (without rewriting the database): all of the above,
  plus `iPod_Control/Speakable` (shuffle VoiceOver, **Unknown** exact name:
  see section 8 and the checklist), `Photos`, `Calendars`, `Contacts`,
  `Notes`, and `iPod_Control/Artwork`.

## 4. Checksum schemes and whether open-source tools solved them

| Scheme | Used by | How it works | Solved in open source? |
|---|---|---|---|
| none | shuffle 1G, 2G (libgpod: checksum NONE) | iTunesSD, no hash | **Yes**: libgpod, podkit, gtkpod |
| none (in practice) | shuffle 3G, 4G | libgpod says "none"; podkit says "requires an iTunes authentication hash". Several community scripts build the 4G iTunesSD without one | **Partly**: standalone scripts, not libgpod. **Unknown:** conflict not resolved on a real shuffle |
| **hash58** | classic 6G/6.5G/7G, nano 3G, nano 4G | Keyed SHA-1 style hash over the database, key built from the device's **FirewireGuid** | **Yes**, "fully reverse engineered" (libgpod). Hash58 models need only the GUID |
| **hash72** | nano 5G (for its SQLite `.cbk`), iPod touch/iPhone OS 2.x/3.x | Not fully understood. A valid hash72 sample from the same device yields enough data to sign any file | **Partly**: libgpod writes a `HashInfo` file derived from a DB that iTunes already wrote once, so a fresh nano 5G or one iTunes never touched cannot be signed. Users report failures with the `.cbk` step |
| **hashAB** | nano 6G, nano 7G (also touch 4G, iPhone 4, iPad 1) | Reverse-engineered from `libhashab32.so`; 20-byte SHA-1 plus 8-byte UUID in, 57-byte result out | **Yes now, outside libgpod**: DigiDNA/hashab (C and WebAssembly, **Unlicense**), iOpenPod uses a WebAssembly version. Old libgpod mailing list: a libhashab binary extension existed for the nano 6G |

- **Source code (libgpod itdb_device.c):** libgpod's model table sets the
  checksum by generation: classic and nano 3G/4G = HASH58, nano 5G = HASH72,
  nano 6G = HASHAB, shuffle = none. If SysInfoExtended is present, the
  database version picks the checksum instead.
- **Source code (podkit docs):** podkit's tests inject a **test
  FirewireGuid** for hash58 and a **synthetic HashInfo** for hash72 (not a
  real device GUID). So a placeholder GUID satisfies libgpod's checks in
  tests; whether a real iPod accepts a wrong GUID: **Unknown** (almost
  surely not; the firmware uses the real GUID).
- **Practical meaning of the FirewireGuid:** it is read from `SysInfoExtended`
  or the USB serial. QueueSync can read the USB serial from IOKit on macOS.
  **Unknown:** whether IOKit exposes it (it should).
- **Wrong hash:** the iPod behaves as if the library is empty (libgpod
  README.SysInfo) or refuses the database (hashab README).

## 5. Open-source tools: status and licences

| Project | Covers | Licence | Status |
|---|---|---|---|
| **libgpod** | classic, nano 3G to 5G (partial), shuffle 1G/2G; nano 6G via a separate binary hash lib; no nano 7G found; no shuffle 3G/4G | `COPYING` present; older note says LGPL-2.1+ | Last release 0.8.3 (about 2013); old README dated 2010; orphaned in Debian. Same as older note |
| **gtkpod, Rhythmbox, Strawberry** | via libgpod | GPL | Same as older note. No shuffle 3G/4G, nano 6G/7G |
| **iOpenPod** (TheRealSavi) | Own writer; "full-size 1 to 5.5G, classic 6/7, mini, **nano 1 to 7**". Shuffle **not yet supported**. iPhone/iPod touch unsupported | **GPL-3.0-or-later** (GitHub) | Active, young (363 commits). Needs FFmpeg installed. Mac builds not notarized |
| **podkit** (jvgomg) | CLI on libgpod. Classic and nano 3G to 5G ("Simulated" tests); **only video 5G "Verified" on a real device**. Nano 6G/7G and shuffle 3G/4G unsupported | **Unknown** (not stated on the page) | Active docs |
| **DigiDNA/hashab** (fork of dstaley/hashab) | hashAB for nano 6G/7G | **Unlicense** (public domain) | Fork has 2 commits; reverse engineered, tested against the original lib |
| **ipodshuffle** (meng89) | Python lib for shuffle 4G iTunesSD, VoiceOver via TTS engines | **MIT** | Archived 2022-04-13 |
| **IPod-Shuffle-4g** (nims11, and Larivact's rewrite) | Python scripts that rebuild the shuffle iTunesSD, M3U playlists, VoiceOver via espeak/svox/macOS `say` | **GPLv2** | Larivact fork 1 commit; nims11 not dated. 3G support "not confirmed" in README |
| **libs4g** (codeberg, hew02) | C library for shuffle 4G iTunesSD | **Unknown** | Hobby project; VoiceOver only a to-do |
| **rebuild_db / shuffle-db** | Python 2 scripts for shuffle 1G/2G | **Unknown** | Old |
| **pygpod** (PyPI) | writes iTunesSD v1 (1G/2G) and v2 (3G/4G) | **Unknown** | Not checked |

### Licence implications (written for a closed-source QueueSync)
QueueSync is now GPL-3.0 ([#170](https://github.com/PaleoLabs/QueueSync/issues/170)),
so the limits below no longer bind it; see the older note's update. Kept
as written:

Same logic as the older note (libgpod LGPL: dynamic link only; GPL tools:
facts only, no code; clean-room Swift writer). New points:
- **hashab (Unlicense)** can be copied into a closed app. The C file is
  small; reimplementing or embedding it is licence-safe. Its legality in the
  wider sense (circumventing Apple's check): **Unknown**, not legal advice.
  Apple's check exists "to stop non-iTunes software" (hashab README).
- **hash58** is documented in libgpod's source (LGPL). A clean-room version
  from the algorithm description is possible; copying libgpod's file would
  carry LGPL.
- **iOpenPod's** hashAB wasm is credited to a third author; iOpenPod itself
  is GPL-3, so QueueSync can read it for facts only.

## 6. Cover art

- **Source code (libgpod itdb_device.c):** all art is `ArtworkDB` + `.ithmb`
  with RGB565 little-endian pixels (JPEG-ID formats in podkit's doc, below).
  Format ids and sizes (width x height):

| Model | Cover art | Photo / full-screen |
|---|---|---|
| classic 6G/6.5G/7G, nano 3G | 1061: 56x56, 1055: 128x128, 1068: 128x128, 1060: 320x320 | 1067: 720x480 (I420), 1024: 320x240, 1066: 64x64 |
| nano 4G | 1055: 128x128, 1068: 128x128, 1071: 240x240, 1074: 50x50, 1078: 80x80, 1084: 240x240 | 1024: 320x240, 1066: 64x64, 1079: 80x80, 1083: 240x320 (640x480 JPEG 1081 not implemented) |
| nano 5G | 1056: 128x128, 1078: 80x80, 1073: 240x240, 1074: 50x50 | 1087: 384x384, 1079: 80x80, 1066: 64x64 |
| nano 6G / 7G | **libgpod: none defined** | none |
| shuffle (all) | none | none |

- The classic and nano 3G chapter-image list: 1055 and 1029 (200x200).
- **Disagreement:** podkit's page lists "iPod Classic" art as **1055 =
  128x128 JPEG** and **1060 = 320x320 JPEG**, while libgpod says
  RGB565 for the same ids. Treat the pixel type as **Unknown** until a real
  classic's `ArtworkDB` is read.
- **Unknown:** art format list and file layout for nano 6G/7G (not in
  libgpod). **Unknown:** whether a screenless shuffle ever shows art (no).
- libgpod resizes JPEG/PNG input itself (from the older note); the
  256 MB per-`.ithmb` cap applies here too.
- Same rule as before: art needs the model from `SysInfo`/`SysInfoExtended`.

## 7. Audiobooks, podcasts, resume

- Media-type bit flags, `bookmark_time` (milliseconds) and
  `remember_playback_position` are in the older note and apply to the classic
  and nano 3G to 5G (same iTunesDB fields).
- **Apple (specs):** classic and nano 4G play **Audible 2, 3, 4**. nano 7G
  adds **Audible Enhanced and AAX/AAX+** (Apple regional page via search).
  `.m4b` with chapters: **Unknown** on all.
- **Source code (libgpod):** podcast support flag is **true for all four
  shuffle generations**; the shuffle has no podcast menu, the flag is only a
  database field. How shuffle audiobook and podcast resume is stored in
  iTunesSD or `iTunesStats`: **Unknown**.
- **Unknown:** nano 6G/7G resume fields (new databases).

## 8. Music

- **Apple, classic 6G:** AAC 16 to 320 kbps, Protected AAC, MP3 16 to 320
  kbps incl. VBR, Audible 2/3/4, **Apple Lossless, WAV, AIFF**.
- **Apple, nano 4G:** same list. **Apple, nano 7G:** AAC and MP3 from
  **8** kbps; ALAC, AIFF, WAV; HE-AAC.
- **Users (Wikipedia, shuffle):**
  - 1G: MP3, AAC, Audible, WAV (no ALAC, no AIFF).
  - 2G: MP3, AAC, Audible, WAV, AIFF (no ALAC).
  - 4G: MP3, VBR, AAC, protected AAC, Audible, WAV, AIFF, **ALAC**.
  - 3G: **Unknown** (not listed).
- No FLAC, OGG or Opus on any of them. QueueSync must transcode FLAC
  (already true for other Apple-style targets? **Unknown**) or skip.
- Tags: the firmware reads **only the database**, not file tags (same as the
  older note; **Source code**, libgpod).
- **Shuffle VoiceOver (3G, 4G):** the shuffle says song and playlist names
  by playing short pre-made audio clips. iTunes generates them with the
  Mac's TTS and stores them on the device. Community scripts generate the
  same clips with espeak, svox, Pico, RHVoice or macOS `say`
  (**Source code**: IPod-Shuffle-4g, ipodshuffle). A QueueSync engine could
  use macOS `say`. **Unknown:** the clip file format and folder (not
  described on the pages read), per-language limits (Wikipedia: 20 languages
  on 3G, 29 on 4G).
- **Unknown:** gapless on classic/nano 3G+ (libgpod stores pregap and sample
  counts; the shuffle 4G format also stores them: libs4g README). Path and
  file-name limits. Browse-by lists on classic (Cover Flow, Genius): the
  database fields are known but **Unknown** per model.

## 9. Playlists

- Database rows, never `.m3u` (see the older note). On-The-Go playlists:
  classic and nano 3G/4G, same `OTGPlaylistInfo` files; nano 5G and 6G/7G:
  **Unknown**.
- **Shuffle 4G:** limited by the database data size (libs4g README: "total
  number of playlists is limited by data size"). The community scripts
  convert M3U to the iTunesSD database. Shuffle 1G/2G: libgpod supports
  playlists but **not smart playlists** (podkit).
- **Source code (libgpod):** "smart playlists" and "Genius" playlists live in
  SQLite on nano 5G: **Unknown** whether QueueSync must preserve them.

## 10. Video and photos

### Video
- **Apple, classic 6G:** three profiles, all up to **640x480, 30 fps**:
  H.264 Low-Complexity Baseline up to 1.5 Mbps; H.264 Baseline up to Level
  3.0 up to 2.5 Mbps; MPEG-4 Simple up to 2.5 Mbps. Audio AAC-LC up to 160
  kbps, 48 kHz stereo. Containers `.m4v`, `.mp4`, `.mov`.
- **Users (Wikipedia):** the classic can actually play up to 720x576 at 5
  Mbps with caveats; not Apple-documented. Use Apple's limits.
- **Apple, nano 4G:** same video limits as the classic. Screen is 320x240
  played sideways ("landscape only", Wikipedia).
- **Nano 3G:** **Users (Wikipedia)**: video added, 320x240 screen; Apple's
  limits not read. **Unknown.**
- **Nano 5G:** also **records** video (VGA, 30 fps, H.264, mono AAC audio;
  EveryMac via search); camera clips land in the iPod's own storage.
  **Unknown:** where the clips are stored and whether QueueSync could pull
  them.
- **Nano 6G:** **no video playback** (Wikipedia). Music videos play audio
  only. **Nano 7G:** Apple regional page lists MPEG-4 and H.264, conflicting
  resolutions (720x576 on one page, 640x480 on another): **Unknown.**
- Shuffle: no video.
- Files go in `iPod_Control/Music/Fxx` with the movie/TV/music-video bit
  (older note, section 7). QueueSync would need transcoding (none today).

### Photos
- **Apple, classic 6G / nano 4G:** JPEG, BMP, GIF, TIFF, PNG, PSD (Mac only).
  Up to 25,000 photos on the classic, 7,000 / 14,000 on the nano 4G.
- **Source code (libgpod):** photo thumbnail formats per generation are in
  section 6. Nano 5G photos use format 1087 (384x384) and 1079.
- Nano 6G/7G photos: Wikipedia and Apple pages don't settle it (EveryMac
  says the 7G can sync JPEG/BMP/GIF/TIFF/PNG). Formats **Unknown**.
- Shuffle: none.

## 11. iPod touch (briefly: why it is out of scope)

- **Source code (podkit docs):** touch, iPhone and iPad **do not mount as
  mass storage**; they use iOS sync (Apple's AFC); the database is
  **cryptographically signed** by iTunes; libgpod cannot sign; supporting
  them means reverse engineering Apple's authentication.
- **Apple (disk-mode page):** "not supported on iPod touch or iPod shuffle."
- **Source code (libgpod):** touch 1G to 3G = HASH72; touch 4G = HASHAB.
  Cover formats 3001 to 3007 (RGB555). iOpenPod: "iPhone, iPod touch ... not
  supported".
- QueueSync is "write files to a drive". The touch has no such drive, and
  Apple Music syncs to it directly. **Out of scope.** Revisit only if QueueSync
  ever talks to Apple's device protocol.
- Out of production: Apple ended the iPod touch in May 2022 (general
  knowledge, **not re-checked here**).

## 12. Popular mods today (stock firmware)

- **Users (iFlash, podkit docs, forums):** **iFlash** adapters (SD, microSD,
  Quad) replace the classic's 1.8" drive (also the 5G/5.5G, mini and others).
  Firmware and database stay stock, so **QueueSync sees an ordinary iPod**.
- **Apple, podkit docs:** "fully supported", no format change. But the
  device differs in a few ways QueueSync must expect:
  - block size **2048 bytes** (normal iPods 512);
  - capacity **above 160 GB** (classic maximum);
  - volume is **FAT32 `DOS_FAT_32`** named "IPOD" in podkit's example;
  - macOS **refuses to auto-mount very large FAT32 volumes** (cards of about
    1 TB and more: podkit's claim, no Apple confirmation). `diskutil mount`
    fails; `sudo mount -t msdos` works. This needs root, which QueueSync,
    sandboxed or not, can't do silently. **Unknown:** the real threshold.
- **Users (iFlash page):** SDXC cards 64 GB and up must be **FAT32** with a
  rebuilt MBR; exFAT cards from the factory cause problems. A 120 GB iPod
  with cards over 128 GB had partition trouble (one comment). 5G with two
  512 GB cards gave restore error 1429; a 160 GB 6G/7G reportedly handled
  2 TB (anecdotes).
- A Mac "Restore" of an iFlash iPod formats it HFS+ on some setups and is a
  source of "red X" boot problems (MacRumors thread title, **Users**).
- **Popularity:** high in the retro community: head-fi has a long "SSD mod
  thread" for 5G/5.5G/6G/6.5G/7G. **Unknown:** units sold.
- **Rockbox** replaces the firmware and is a different, simpler player (no
  database). Status from the Rockbox target table (mirror): **classic stable**;
  nano 3G and 4G have port pages (status **Unknown**); nano 5G, 6G, 7G: no
  evidence of a port. Not part of this note; see ROCKBOX_IPOD_VIDEO.md.

## 13. Per-generation database sync summary (what changes from the old note)

- **Play counts back:** same `Play Counts` file on classic, nano 3G/4G.
  **Unknown** for nano 5G (SQLite `Play Counts`/`Dynamic.itdb`?), nano
  6G/7G, shuffle 1G to 4G (shuffle: `iTunesStats`, libgpod reads it; layout
  **Unknown** here).
- **SysInfoExtended** is needed for classic and nano 3G+ so libgpod can
  find the GUID (and the SQL post-processing for the nano 5G).
- **Firmware:** classic last version 2.0.5 (**Users**/Wikipedia infobox,
  2009 revision). Others: **Unknown**. Updates come with Finder; no custom
  firmware besides Rockbox on the classic.

## 14. What this means for QueueSync

- All of these need the "database-writing player" kind already described in
  the older note. New pieces beyond it: **hash58** (classic, nano 3G, 4G),
  **iTunesCDB compression + SQLite + hash72** (nano 5G), **hashAB + a
  new DB flavour** (nano 6G, 7G), **iTunesSD + VoiceOver** (shuffle).
- The definition's checksum field would be one of: `none`, `hash58`,
  `hash72`, `hashAB`; plus `dbFormat` = `iTunesDB`, `iTunesCDB+sqlite`,
  `iTunesCDB`, `iTunesSD`. Art format list per generation as in section 6.
- **Recognition:** vendor `0x05AC` + the product ID above + `iPod_Control`.
  Classic 6G/6.5G/7G may share `0x1261`: use `ModelNumStr` /
  `SysInfoExtended` to tell them apart.
- **Sibling definitions:** (a) classic 6G/6.5G/7G + nano 3G + nano 4G (hash58;
  nano 4G has 240x320 portrait screen, so art set differs); (b) nano 5G
  (hash58 + hash72 + SQLite); (c) nano 6G/7G (hashAB, no art format known);
  (d) shuffle 1G/2G (iTunesSD v1); (e) shuffle 3G/4G (iTunesSD v2 + VoiceOver);
  (f) iFlash classic = (a) plus the large-FAT32 mount workaround.
- **Never advise "erase disk"**; always keep the firmware partition.

## 15. Device checklist (to check on real devices)

- `system_profiler SPUSBHostDataType` in normal and disk mode for: classic
  6G, 6.5G, 7G, nano 3G, 4G, 5G, 6G, 7G, shuffle 1G, 2G, 3G, 4G: IDs,
  strings, serial (is it the FirewireGuid?).
- `diskutil list` / `diskutil info` / `ioreg -r -c IOMedia -l`: SCSI strings,
  partition scheme, file system, volume name, journal state, read-write
  mounting; shuffle partition layout; nano 6G/7G partition layout.
- Does the nano 6G/7G mount in normal mode, or only in disk mode?
- `iPod_Control` listing on each: where `iTunesDB` / `iTunesCDB` /
  `iTunes Library.itlp` / `iTunesSD` live; `Speakable` folder for the shuffle;
  `SysInfo` and `SysInfoExtended` contents.
- Does a database with a **placeholder** FirewireGuid work, or only the real
  one? Does the classic accept hash58 from a clean-room writer?
- nano 5G: does a database written from scratch (no iTunes-written file
  first) boot? Does the `.cbk` verify?
- nano 6G/7G: does hashAB from the Unlicense code satisfy the firmware? What
  is the database format version and where are the art files?
- Shuffle 3G/4G: is there any hash in `iTunesSD`? (libgpod says none,
  podkit says an auth hash.) VoiceOver clip format and filenames. Is a
  brand-new empty shuffle a valid starting point?
- Read `Play Counts` / `iTunesStats` layouts after listening on each model.
- Audio: ALAC/AIFF on shuffle 3G; `.m4b` chapters on nano; gapless.
- Video: classic and nano 3G/4G/7G playback at 640x480; nano 7G limits.
- Photos on nano 6G/7G, art formats on nano 6G/7G (pull `ArtworkDB`).
- iFlash classic: block size, FAT32 volume name, mount behaviour for cards
  of 128 GB, 512 GB, 1 TB on current macOS.
- Whether `diskutil eject` triggers the "OK to disconnect" and reload on
  each.

## 16. Effort for QueueSync

Shared work (from the older note's table): the iTunesDB reader/writer
(items 1 and 2 there), file placement, metadata mapping, playlists, play
counts, art, model detection, recognition, UI/definition work. They are not
repeated here. Everything below is the **extra** work for each generation, in
rough weeks for one person who already built the older-iPod engine.

### classic 6G / 6.5G / 7G (hash58)
- **What works:** libgpod and podkit already write these (simulated tests, no
  real classic "Verified" in podkit). hash58 is fully reverse engineered and
  needs only the FirewireGuid. Audio, ALAC, video at 640x480, photos, art
  formats all documented.
- **Extra work:** read the GUID (IOKit serial or `SysInfoExtended`); a
  clean-room hash58 in Swift (S to M, 1 week); art writer for 1060/1055/1061
  (M); classic video transcoding (L).
- **Blockers:** none technical. Bad hash makes the iPod look empty.
- **Risks:** need a real classic to test; the 7G USB ID is **Unknown**;
  hard-drive failures; iFlash variants (2048-byte blocks, big FAT32) add mount
  problems QueueSync can't fix. The best next target after the 5G.

### nano 3G and 4G (hash58)
- **What works:** same hash58 path; libgpod covers both. Art formats are
  known (4G: six cover formats; 3G shares the classic's).
- **Extra work:** about 1 to 2 days beyond the classic (art table, screen
  orientation, video 320x240 vs 640x480).
- **Blockers:** none. **Risks:** flash nanos are small (4 to 16 GB); USB IDs
  `0x1262` / `0x1263` come from wikis only; conflict with podkit on `0x1263`.

### nano 5G (hash58 on iTunesCDB, hash72 on SQLite `.cbk`)
- **What works:** libgpod "partial" support; podkit lists "Simulated".
- **Extra work:** iTunesCDB compression, SQLite database writing (several
  `.itdb` files plus the `post-process` SQL from `SysInfoExtended`), hash72
  and `HashInfo` (L, 2 to 3 weeks, mostly reverse-engineering from libgpod
  because hash72 is "not fully understood").
- **Blockers:** libgpod needs an iPod where **iTunes already wrote at least
  one song** (the HashInfo seed). QueueSync would have to ask the user to
  restore/sync once with Finder first. Users report the `.cbk` step failing
  and music vanishing after eject (libgpod mailing list, 2010 to 2014).
- **Risks:** high. Camera, FM, pedometer data live elsewhere. Needs a real
  nano 5G. Weakest case-for-effort among the screened nanos.

### nano 6G and 7G (hashAB)
- **What works:** hashab (**Unlicense**) is usable in a closed app; iOpenPod
  claims nano 1G to 7G support (GPL; read for facts only).
- **Extra work:** iTunesCDB flavour, whatever database tables they use
  (**Unknown**), hashAB integration, art and photos (formats **Unknown**; libgpod
  has none): reverse-engineering from iOpenPod and a real device (L to XL).
- **Blockers:** libgpod doesn't cover the 7G; podkit says unsupported; the
  mass-storage mode itself is uncertain (disk mode only, macOS Ventura and
  Sequoia reports of the 7G not mounting).
- **Risks:** high. The nano 7G is the newest and can be reflashed only with
  Finder. Small popularity. Do last, or never.

### shuffle 1G and 2G (iTunesSD v1, no hash)
- **What works:** libgpod and podkit support them (simulated), music and
  playlists only, no art, no VoiceOver. Python scripts exist. FAT32 always.
  Easiest of all: no checksum, no screen.
- **Extra work:** an iTunesSD writer (S to M, a few days), play counts from
  `iTunesStats`.
- **Blockers:** none. **Risks:** very old, 1 to 2 GB; 1G has no ALAC/AIFF; 2G
  no ALAC; QueueSync must transcode. Market tiny.

### shuffle 3G and 4G (iTunesSD v2, VoiceOver)
- **What works:** several small community tools (Python, C) build the 4G
  `iTunesSD` and VoiceOver clips; macOS `say` can make the clips.
- **Extra work:** iTunesSD v2 writer (M); VoiceOver clip generation and
  naming (M, **Unknown** format); playlist limit handling.
- **Blockers:** the **hash question**. libgpod: "none"; podkit: "requires an
  iTunes authentication hash". The scripts suggest none is needed for the 4G.
  Resolve on a real device before any commitment. 3G: **Unknown**.
- **Risks:** 2 GB devices, VoiceOver language handling; hobby tools can
  "destroy data" (ipodshuffle README). Low value.

### iPod touch
- **Out of scope** (section 11).

### Overall
- **Suggested order (for Brian to decide):** finish the 5G/5.5G (older note),
  then classic + nano 3G/4G together (hash58, same engine plus a GUID and
  a hash). Shuffle 1G/2G are the cheapest add-ons. Nano 5G and nano 6G/7G
  only on demand; they need reverse engineering beyond libgpod, and nano 5G
  needs iTunes-seeded devices.
- **Licence summary:** use libgpod for facts (or LGPL dynamic link);
  hashab (Unlicense) can be copied; everything GPL (iOpenPod, shuffle
  scripts, gtkpod) is "facts only".
- **Marketing risk:** same as the older note: small, shrinking market, Rockbox
  and iOpenPod exist, and macOS tools (Finder) already cover these iPods.

## 17. Sources

- https://jvgomg.github.io/podkit/devices/ipod-internals
- https://jvgomg.github.io/podkit/devices/supported-devices
- https://jvgomg.github.io/podkit/troubleshooting/macos-mounting
- https://raw.githubusercontent.com/fadingred/libgpod/master/src/itdb_device.c
- https://sources.debian.org/src/libgpod/0.8.2-7/README.overview
- https://sources.debian.org/src/libgpod/0.8.2-7/README.SysInfo
- https://github.com/fadingred/libgpod
- https://github.com/TheRealSavi/iOpenPod
- https://github.com/DigiDNA/hashab
- https://github.com/meng89/ipodshuffle
- https://github.com/Larivact/ipod-shuffle-4g
- https://github.com/nims11/IPod-Shuffle-4g
- https://codeberg.org/hew02/libs4g
- https://wiki.yuo.be/dop:ipod_pids
- https://theapplewiki.com/wiki/User:Kirb/Sandbox/List_of_iPods_by_device_identifier (403; read via search snippet)
- https://oemdrivers.com/devid/usb-vid_05ac-pid_1266
- https://support.apple.com/112478 (classic specs)
- https://support.apple.com/112320 (nano 4G specs)
- https://support.apple.com/112039 (nano 7G specs, via search)
- https://support.apple.com/en-ie/101325 (disk mode)
- https://en.wikipedia.org/wiki/IPod_Classic
- https://en.wikipedia.org/wiki/IPod_Nano
- https://en.wikipedia.org/wiki/IPod_Shuffle
- https://www.iflash.xyz/prepare-sdxc-exfat-for-use-with-the-ipod/
- https://discussions.apple.com/thread/255978644 (nano 7G not mounting on Sequoia, via search)
- https://sourceforge.net/p/gtkpod/mailman/message/30876510 (libhashab and nano 6G, via search)
- /Users/brian/XCode/QueueSync/docs/research/IPOD_STOCK_OLDER.md
- /Users/brian/XCode/QueueSync/docs/research/ROCKBOX_IPOD_VIDEO.md
