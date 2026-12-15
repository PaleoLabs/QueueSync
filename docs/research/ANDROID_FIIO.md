# FiiO Android players: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (Android card basics: MediaStore, `.nomedia`, standard folders, adopted storage, the Android telltales). This note only covers what is FiiO-specific.

Each fact is labelled:

- **FiiO** — FiiO's own site, spec pages, support (FAQ) articles, firmware notes.
- **Users** — reviews, retailers, forum posts.
- **Source code** — none read for this note.
- **Unknown** — nothing found; it goes on the device checklist.

Coverage is thin in places. Head-Fi was not fetched (only search snippets). Most FiiO FAQ pages found are for the older X/M models (M11, M5, X-series) and may not match the current FiiO Music app. Treat those as leads.

## 1. The players in one paragraph

All of FiiO's current "M/JM" DAPs run a lightly customised Android with FiiO's own **FiiO Music** app, and an optional **Pure Music mode** (see section 12). They have a microSD slot (two on the M27) and internal storage. They are popular audiophile players (**Users**: many reviews, a large Head-Fi thread per model).

| Model | Android (shipped) | Chip | Internal | Card slots | In production? | Price at launch |
|---|---|---|---|---|---|---|
| JM21 | 13 (**FiiO**) | Snapdragon 680 | 32 GB or 64 GB | 1, "up to 2 TB" (**FiiO**) | **Users:** current. A Japan edition (64 GB) dated 2026-01-23 | $199 (3 GB/32 GB) (**Users**); ~39,600 yen in Japan (**Users**) |
| M21 | 13 (**FiiO** page title) | Snapdragon 680 | 64 GB | 1, 2 TB | **Users:** current (a retailer calls the M17 sold out and points to it) | $329 (**Users**) |
| M23 | 10 shipped (**Users**); FiiO promised 12 (**Users**) | Snapdragon 660 | 64 GB | 1, 2 TB | **Users:** current | $699 (**Users**) |
| M27 | 13 (**Users**) | Qualcomm QCS6490 ("Dragonwing 6490", **FiiO**) | 256 GB | **2**, 2 TB each (4 TB total, **FiiO**) | **Users:** current, newest flagship | $1,799 aluminium (**Users**); other prices conflict |
| M15S | 10 (**Users**) | Snapdragon 660 | 64 GB | 1, 2 TB | **Unknown** (FiiO still lists firmware for it, 2026) | $999 (**Users**) |
| M11S | 10 (**Users**) | Exynos-class? **Unknown** | 32 GB | 1, 2 TB (**Users**) | **Unknown** (still in firmware list, 2026) | $499 (**Users**) |
| M11 Plus (ESS) | Android 10 (**Users**; FiiO page gives no version) | Snapdragon 660 | 64 GB | 1, 2 TB | **Unknown** (still in firmware list, 2026) | $699.99 (**FiiO** AliExpress link) |
| M17 | 10 (**Users**) | Snapdragon 660 | 64 GB | 1, 2 TB | **No** (retailer: discontinued; **Users**) | $1,799 (2021) |

Notes:

- The M23 official page does not state its Android version. Reviews say Android 10; one review (Stereonet) says 12. FiiO said it would move to 12 (**Users**). **Unknown** what it ships now. FiiO's June 2026 firmware update covers M23 (**Users**), so it is supported.
- The M11S chip was not found. M11S, M15S, M11 Plus and M17 are all Android 10, which ended Google support in 2023 (**Users**). Fine for a music player; matters only for how new the scanner is (ANDROID_GENERAL section 12).
- The M11 Plus has an LTD variant (Android 10, 4.4 mm line out). Its firmware is not interchangeable with the standard M11 Plus (**Users**).
- Older FiiO Androids (M11, M11 Pro, M15, M5, M6, M7, M9, X-series) run Android 7 on Exynos 7872 or older (**Users**); not covered here beyond a mention. They share the FiiO Music app and folder conventions.

## 2. Connecting to a Mac

- **FiiO:** the Mac connection is **MTP only**. FiiO's FAQ for the M11 Plus, M11S, M15S, M21, M23 and M27 all say the same: Windows needs no driver, and **Mac needs a driver**, which is the **Android File Transfer** app. No FAQ mentions a USB mode setting or a mass-storage option.
- **FiiO (odd detail):** when you plug in, a **"NO NAME" volume** appears on the Mac desktop. It carries a `Mac` folder, then `MAC OS MTP Client`, holding `Android File Transfer.dmg`. So **a drive does show up, but it is a small installer disk, not the music storage.** QueueSync must not take it for the player's card or storage. **Unknown:** its size, file system, whether read-only, and how long it stays.
- **Users (Sony support note):** Android File Transfer has not been downloadable from Google since July 2024. So Mac owners will struggle. That is the reason QueueSync's card-reader route is useful.
- **FiiO (M23 FAQ):** Windows can show "M17/R7" as the disk name if the PC saw an M17 or R7 earlier. This is Windows only. It suggests M17, M23 and R7 share USB IDs or a driver identity (**Unknown**).
- **USB IDs:** vendor `0x2972` (FiiO) is confirmed (**Users**: FreeBSD forum for the KA17, with product `0x0093`). Windows driver listings show FiiO "M series" with product IDs **0x0044, 0x0045, 0x0046** and the M5 as **0x0040** (**Users**, drivermax listings). Which model has which, and the manufacturer, product, serial and any SCSI disk strings: **Unknown** for every model here. The `usb.ids` file was not readable this run. Because the storage is MTP, a Mac user sees no disk strings for the player anyway. Only the "NO NAME" disk has SCSI strings, **Unknown**.
- **Recognition:** by USB ID is not useful for QueueSync, since the player offers no mass storage. Card detection (ANDROID_GENERAL section 5) is the route.
- **Card file system:** **Unknown** what FiiO formats a card as. FiiO says nothing found about exFAT/FAT32 limits. Android's own rules apply (ANDROID_GENERAL section 4). Dual cards on the M27: both are plain removable cards (**Unknown** whether adopted storage is blocked).

## 3. Folder layout

- **FiiO (M11 FAQ):** FiiO's own advice for external playlists is to copy music to the **root** of the internal storage or the card, then put the playlist at the root too. Music can live anywhere on the card; the app's scan can be limited to chosen folders.
- **FiiO (M11 firmware note, via search):** the FiiO Music app keeps its own data under `Android/data/com.fiio.music/files/playlist` on internal storage (exports, **Users** summary of FiiO). So internal playlists are in **internal storage**, never the card. **Unknown** whether the same applies to the card on M-series with Android 11+ (scoped storage).
- **FiiO:** older X-series put a `FiiOMusic/crash` folder in internal storage for crash logs. Not on the card (**Unknown** for current models).
- **Unknown:** any hidden FiiO folder or database file on a card. Assume none; the library lives in the app database on internal storage.
- Where each content kind goes: see ANDROID_GENERAL section 3 (`Music/`, `Podcasts/`, `Audiobooks/`, `Movies/`, `Pictures/`). FiiO says nothing different.

## 4. Music (FiiO Music app)

- **FiiO (spec pages, M11 Plus / M15S / M27):** lossless: DSD (64 to 512 on newer models), DXD, APE, **Apple Lossless**, AIFF, FLAC, WAV, WMA Lossless. Lossy: MP3, OGG, WMA, AAC. So all Apple Music formats play on the M11 Plus, M15S, M27. The JM21 and M23 pages gave no format list; assume the same (**Unknown**).
- **FiiO:** local decoding up to 384 kHz / 32-bit and DSD256 (JM21, M23, M15S, M11 Plus). USB Audio output up to 768 kHz / DSD512. MQA is fully decoded on the M23, M15S and M11 Plus.
- **FiiO (FAQ):** *Settings, Scan for songs* scans all music or only chosen folders. A filter can skip tracks under 60 seconds, or below a set size (3, 6 or 12 MB per one FAQ, **Users** snippet). Newer app versions update incrementally (only new songs). **Warning for QueueSync:** the short-track filter can hide short songs, interludes and tracks under 60 s. Check the owner's setting.
- **FiiO:** the scan is **manual by default** as far as found. **Unknown** whether insertion of a card triggers a rescan on its own. Android's own scan (the MediaStore) still runs in the background.
- **FiiO (FAQ):** if a scan freezes, reopen the app, use *Settings, Reset database*, and scan again.
- **Users:** a reset of the FiiO database does not clear stale cover art.
- **Unknown:** tags read (album artist, disc number, compilation, sort tags) and browse modes. The FiiO Music app browses by Songs, Artists, Albums, Genres, Folders (**Users**, general knowledge of the app; not verified here). **Unknown:** gapless, file name length, characters it can't show.

## 5. Playlists

- **FiiO (FAQ, M3K/M5/M6/M7/M9/M11, JM21, M21 by title):** the app plays **external `.m3u`** playlists. Two kinds: the app's own **internal playlists** (made in-app; stored in the app's data) and external m3u files.
- **FiiO:** an external m3u is **only visible in the Folder view, not in the "Playlist" section**. Open the file there, then tap the tick icon in the top right to import/play it. **Users** confirm that a playlist imported through MusicBee does not appear in the Playlist section.
- **FiiO (path style):** the FAQ tells owners to edit the m3u so paths are **absolute with forward slashes**. A foobar2000 export has the PC drive letter (`C:\...`) replaced by:
  - `/storage/emulated/0/` for internal storage,
  - `/storage/external_sd/` for the card,
  - `/storage/external_sd1/` or `/storage/external_sd2/` for the M11 (two slots on that model).
  All backslashes become `/`.
- **FiiO:** a playlist for card music **must be saved on the card** (at its root); a playlist for internal music on internal storage.
- **Warning:** the `/storage/external_sd/` paths are for old FiiO builds (Android 7 / M11 era). On Android 10+ the card is normally `/storage/XXXX-XXXX/`. **Unknown** whether FiiO Music on the M23, M27, JM21 or M21 still maps `external_sd`, or whether relative paths work. This is the biggest playlist unknown (checklist).
- **Unknown:** encoding (UTF-8, BOM), line endings, `#EXTM3U` / `#EXTINF`, `.m3u8`, limits, file name rules. The FAQ is silent.
- **Users:** one forum poster says HiBy Music can import an m3u on these players. Anecdotal; HiBy is an app that must be installed.
- **FiiO Music cannot export** to the card as far as found (internal playlists live in the app folder on internal storage).
- Fallback for QueueSync: a relative `.m3u` at the card root is the first thing to test (ANDROID_GENERAL section 7); keep the absolute-path variant as option B.

## 6. Album art

- **FiiO (FAQ):** only covers the default (placeholder) cover, set in *Settings, Theme*. Nothing on embedded vs folder art, file names, or size limits.
- **Users:** stale art stays after replacing it, even after a full rescan or database reset (one report).
- **Unknown:** file names the app accepts (`cover.jpg`, `folder.jpg`), size limits, progressive JPEG. Release notes mention better online album-cover matching (FiiO Music V3.1.4, 2022; **Users** snippet), meaning the app can also fetch art online.
- Best bet: embedded art plus `cover.jpg` (ANDROID_GENERAL section 8).

## 7. Audiobooks

- **Unknown.** FiiO has no audiobook mode in anything found. **Users (FiiO M5 / M6 threads, older):** resume and bookmarking for audiobooks and podcasts was a repeated request and FiiO said it hoped to add it. M5 has "resume mode" off by default (**Users**). Whether the current FiiO Music app resumes per file, and whether `.m4b` chapters work, is **Unknown**.
- Android flags `Audiobooks/` (Android 10+, ANDROID_GENERAL section 3). On the Android 10 models that works; the FiiO app's own use of it is **Unknown**.
- Owners who want audiobooks should use Poweramp or similar (ANDROID_GENERAL section 9).

## 8. Podcasts

- **Unknown.** No podcast mode or folder found in FiiO Music. Android's `Podcasts/` folder applies.

## 9. Video

- **Unknown.** No FiiO page found listing video playback. The JM21 page even says the USB DAC mode is not meant for watching videos. Android video apps (VLC, MX Player) may be installed by the owner, since the players run Google Play (**Users**, M17). The built-in gallery/video app, formats and limits: **Unknown**.

## 10. Photos

- **Unknown.** Android's own gallery rules (`Pictures/`, `DCIM/`; ANDROID_GENERAL section 10). Nothing FiiO-specific found.

## 11. Other

- **Lyrics (FiiO FAQ):** an `.lrc` file with **the same file name as the song**, in the same folder. Tap the cover to switch to the lyrics view. **FiiO (older FAQ):** embedded lyrics are not supported; newer app versions: **Unknown**.
- **Play counts, ratings:** the app has built-in lists: Favorites, Recently Played, Most Played, Recently Added (**FiiO** FAQ). They are in the app database, not a file on the card. QueueSync cannot read them back.
- **Wi-Fi, Bluetooth, streaming:** present. The JM21 page says only streaming apps are recommended with its 3 GB RAM (**FiiO**). Bluetooth receive mode, AirPlay (M11 Plus, M15S, M23?, M27), Roon Ready (M23) and coaxial decode (M27) exist (**FiiO**).
- **USB DAC mode:** works with a Mac with no driver (**FiiO**). Not related to sync.

## 12. Pure Music mode and "Android-free" modes

- **FiiO:** the spec pages for the JM21, M23, M15S, M27 and M11 Plus list **Pure Music** as a "working mode" next to Android, USB DAC, Bluetooth receiving and AirPlay.
- **Users (review of the JM21):** it disables most of the Android back end; the reviewer heard no difference. **Users (retailer, M27):** Pure Music opens FiiO Music full screen while Android services still run.
- **Unknown:** whether card access, the media scan or MTP behave differently in Pure Music mode. For sync it should not matter: files on the card are what they are. Test whether the library is rebuilt on mode change (checklist).
- A separate "Desktop mode" (M21, JM21, M23, M27) powers from USB and bypasses the battery. Not related to sync.

## 13. Firmware

- **FiiO:** updates are **online** (notification, or *Technical Support, Firmware Upgrade, Check for updates*) or **local**: download the zip from FiiO's site, copy it **unzipped** to internal storage or the card, then *Technical Support, Firmware Upgrade, Local Upgrade*. Battery must be above 30%.
- **FiiO:** the M23 FAQ does not say where the version is shown. **Unknown** (probably the same Technical Support menu).
- **Users / FiiO news:** on 2026-06-30 FiiO released a firmware update covering the M11 Plus, M11 Plus LTD, M17, M11S, M15S, M23, R7 and R9. It added "Pod Mode" and "Cassette Mode" themes. It came with FiiO Music V3.1.5. Version numbers: **Unknown**. Earlier: M23 FW1.0.4 (**Users**, undated), M11 Plus FW1.0.2.
- **Custom firmware:** none found. The players are locked Qualcomm Android; no Rockbox.

## 14. What this means for QueueSync

- All these models fit the **generic Android card** definition from ANDROID_GENERAL, with a FiiO flavour for playlists (a root-level `.m3u`, imported by hand in Folder view).
- **Content kinds:** music on, audiobooks and podcasts on through the Android folders (FiiO app support unknown), video and photos off for now.
- **Playlist style:** m3u at the card root. Path style is the biggest unknown: FiiO's own FAQ says absolute `/storage/external_sd/...`, and relative paths were not found. Both should be test cases. Tell the owner the playlist shows in Folder view and must be opened and imported (tick icon), not found in the Playlist tab.
- **No USB recognition.** There is no mass-storage mode, so card detection is the only route. A FiiO card has no FiiO-only marker found (**Unknown**); suggest the owner picks "FiiO" from the Android list.
- **Warn about the "NO NAME" volume** and make sure QueueSync never writes there (small installer disk).
- **Warn about the short-track scan filter** (skips tracks under 60 s) and a manual scan (maybe no auto rescan).
- One definition can serve the whole M/JM line, with per-model rows only for card-slot count (M27: two) and the Android version (10 on M11 Plus / M11S / M15S / M17 / M23 vs 13 on JM21 / M21 / M27).
- **Non-Android FiiO players:** none found in this research. FiiO's Android-free products are the **SNOWSKY** line (own sub-brand; already covered, not repeated), plus non-sync devices: the **R7 / R9 / R3** desktop streamers (Android-based, no card slot as far as found; **Unknown**), **DM13 / DM15** CD players, **BTR** Bluetooth receivers, **KA** USB DAC dongles. None is a card-sync target. An unverified lead is the **FiiO FX / "Echo"** type pocket players; not checked here.

## 15. Device checklist

- [ ] Plug each model into a Mac: what disks show, including the "NO NAME" volume (size, format, read-only, SCSI strings, USB IDs, manufacturer/product/serial)?
- [ ] Is there any USB mode setting (MTP, PTP, storage, charge) on JM21, M21, M23, M27, M15S, M11S, M11 Plus?
- [ ] Card format that the player makes (file system, MBR/GPT/none, volume label), and can the player read exFAT?
- [ ] Does FiiO Music import a **relative** `.m3u` from the card root? Does it accept `/storage/XXXX-XXXX/...`? Does `/storage/external_sd/...` still work on Android 10 and 13 models? `.m3u8`, BOM, CRLF, `#EXTINF`?
- [ ] Which folders does the app look in for playlists on its own? Any auto import?
- [ ] Do `._*` files and `.DS_Store` show as bad tracks in FiiO Music?
- [ ] Does the app rescan when a card is inserted or mounted, or only on a manual scan? Does the scan skip short tracks by default?
- [ ] ALAC and AAC `.m4a` from Apple Music: tags (album artist, disc, compilation, sort) and gapless?
- [ ] Album art: `cover.jpg` / `folder.jpg` accepted? Embedded art size limit? Progressive JPEG?
- [ ] `.m4b`: chapters, resume position, `Audiobooks/` support in FiiO Music.
- [ ] Embedded lyrics in the current app version.
- [ ] Android version on each model now (M23 especially: 10 or 12?). Does it create `Recordings/`?
- [ ] Does Pure Music mode change card access or force a rescan?
- [ ] M27: card 1 vs card 2 paths, and whether both are scanned.
- [ ] Which models are still in production (M11 Plus, M11S, M15S, M23, M21, JM21)?
- [ ] Is a built-in video player or gallery included? Formats and folders.

## 16. Sources

https://fiio.com/newsinfo/168518.html
https://fiio.com/newsinfo/69472.html
https://fiio.com/newsinfo/49385.html
https://www.fiio.com/newsinfo/1150553.html
https://fiio.com/newsinfo/518430.html
https://fiio.com/newsinfo/754182.html
https://fiio.com/newsinfo/908669.html
https://fiio.com/newsinfo/908670.html
https://www.fiio.com/newsinfo/825421.html
https://fiio.com/newsinfo/1045495.html
https://www.fiio.com/newsinfo/1104902.html
https://fiio.com/m23_parameters
https://fiio.com/m15s_parameters
https://fiio.com/m11plusess_parameters
https://www.fiio.com/m27_parameters
https://fiio.com/JM21
https://www.fiio.com/M21
https://www.fiio.com/fiionews
https://www.notebookcheck.net/Fiio-announces-slender-JM21-2026-DAP-DAC-with-balanced-headphone-output-for-high-resolution-music-enthusiasts.1206738.0.html
https://www.techradar.com/audio/this-affordable-new-hi-res-music-player-is-the-ipod-replacement-ive-been-waiting-for
https://www.androidcentral.com/accessories/audio/fiio-m23-review
https://www.stereonet.com/uk/reviews/fiio-m23-dap-review
https://amp.apos.audio/blogs/news/fiio-m17-dap-price-release-date-and-specs
https://bloomaudio.com/collections/dacs-and-amps/products/fiio-m27
https://headfonics.com/fiio-m15s-review/
https://www.head-fi.org/threads/fiio-m11-plus-ltd-thxaaa-78-android-10-0-2-5-3-5-4-4-powerful-output-4-4-lo-output-dual-ak4497-dac-chips-4gb-ram-64g-flash.956910/
https://www.head-fi.org/threads/fiio-m6-portable-high-resolution-lossless-music-player-embracing-a-wireless-future.895315/page-29
https://forums.freebsd.org/threads/problem-setting-up-my-fiio-ka17-on-freebsd-via-fiio-control.103906/
https://drivermax.com/FiiO-M-series-FiiO-USB-VID-2972-PID-0044-5_50_0_19900-2022-12-02-4560672-driver.htm
https://helpguide.sony.net/dmp/nwa100/v1/en/contents/TP0002433025.html

## Re-check, 2026-12-10 (before writing the definition)

Read again at FiiO's site. These correct the sections above:

- **Playlists (FiiO):** the m3u FAQ was updated 2025-06-12 and names the
  JM21 and M21 in its title and steps, so `/storage/external_sd/` at the
  top of the card isn't only old advice (section 5). It shows the import:
  Folder, open the playlist, tick, select all, playlist icon. Relative
  paths are in no FiiO source. Unknown: whether it works on the M23 and M27.
- **"NO NAME" disk (FiiO):** in the Mac FAQs for the M11S, M11 Plus, M15S
  and M23 only, not the M21, JM21 or M27 (section 2 says all six).
- **Formats (FiiO):** the M27's page lists all; the JM21's, M21's and
  M23's list none.
- **Covers (FiiO):** only the X5 II's FAQ: `cover.jpg`, `album.jpg` or
  `front.jpg` beside the songs, 1024 px or less advised.
- **Android (FiiO):** JM21 and M21 on 13. The other pages don't say.
- **Scan (FiiO):** Settings (top left), Scan for songs; undated, names no
  current model. The 60-second filter's default isn't stated.
- **Not found:** card formats, audiobook resume, `.m4b`, where the version
  shows. The JM21 and M21 manuals were read only as ManualsLib copies; the
  M23 and M27 manuals weren't read.

## Manuals read, 2026-12-11

Closes the gap above: FiiO's own copies, linked from its forum's manual list
(https://forum.fiio.com/note/showNoteContent.do?id=202105201631166296804&tid=17).
Read: M27, M21, JM21, M15S, M11S, M11 Plus and M17 complete manuals, and the
M23's quick start guide, the only M23 manual listed.

- **Scan, corrected:** on the M27, M21 and JM21 (pictures), Settings is at the
  bottom right and the home screen's button says **Scan for music**. The
  M15S and M11 Plus have the gear at the top left; the M11S's Settings says
  Scan for music. The FAQ's "Scan for songs" is older. The M23's guide shows
  no FiiO Music screen, and no manual shows the new Settings screen itself.
- **Covers:** FiiO Music 3.3.0 (2025-06-12) added "Use cover image in the same
  folder": a song with no embedded cover uses the folder's first image. Its
  default isn't stated.
- **Playlists:** no manual mentions `.m3u`. FiiO Music 3.1.8's notes say it
  imports and exports M3U, without steps or paths.
- **NO NAME disk:** the JM21's manual has it too, so the list above is short.
- **Resume:** the M11S's Settings shows Resume, off; not explained.
- **Not in any manual:** file systems, formats, the scan filters, `.m4b`.
- **Newer Android models, not defined:** FiiO Music's downloads also name the
  M25, M33 R2R and DT11.

## M25, M33 R2R and DT11, 2026-12-15

For "Newer Android players: add the FiiO M25, M33 R2R, DT11 and HiBy M500
MIKU" (#215). FiiO's forum manual list has only a **quick start guide** for
each (https://fiio-instruction.fiio.net/快速入门/2026/M25.pdf, `M33 R2R.pdf`,
`DT11.pdf`), read as page images; no complete manual is listed, which is a
gap for all three. The guides cover buttons, ports and modes, not formats,
the app, playlists or content kinds.

| | M25 (and M25 R2R) | M33 R2R | DT11 |
|---|---|---|---|
| What it is | portable player, M15S successor (**Users**) | portable player, FiiO's first R2R player | "Portable Android HD Digital Turntable", "Music Transport" (**FiiO**). FiiO lists only digital outputs ("optical, dual coaxial, and dual Type-C digital outputs") and no headphone jack, so it plays through a DAC |
| Chip, Android | QCS6490 (as the M27) (**FiiO**); Android version on no FiiO page; 13 only in a Japanese listing (snippet) | Snapdragon 680, "Android13" (**FiiO**) | Snapdragon 680, "Android 13" (**FiiO**) |
| Card | one microSD slot (guide), "up to 2TB" (**FiiO** spec and FAQ) | "up to 2TB" (**FiiO** spec and FAQ); slot count from a review, guide not opened | one slot (guide), "maximum capacity of 2TB" (**FiiO** FAQ) |
| Modes | Android, Pure Music, AirPlay, USB DAC, Bluetooth receiving (**FiiO**, guide) | the same (**FiiO**) | the same (**FiiO**) |
| FiiO Music | named in FiiO Music 3.3.6's download line (2026-11-30): "for DT11/JM21/M21/M25/M27/M33 R2R" (**FiiO**); FAQ: "Some functions are available only in FiiO Music" | the same line, and in every line since 3.3.1 (2026-03-02) (**FiiO**) | the same 3.3.6 line (**FiiO**) |
| Formats | "Apple Lossless", AIFF, FLAC, WAV, DSD512; lossy "MP3, OGG, WMA, etc."; AAC not named (**FiiO** spec) | the same, DSD256 (**FiiO** spec) | the same, DSD256 (**FiiO** spec) |
| Screen | 5.5 in, 1080 × 2160 (**FiiO**) | 5.5 in, 1080 × 2160 (**FiiO**) | 4.7 in, 750 × 1334 (**FiiO**) |
| Mac | Android File Transfer (**FiiO** FAQ) | Android File Transfer, internal storage or card (**FiiO** FAQ) | Android File Transfer (**FiiO** FAQ); one USB-C port for data (guide) |
| On sale | yes; Japan 2026-10-23 (snippet); about $1,250 (snippet) | yes, since early 2026; about $650 (review); many reviews | "Now Officially Launched" (**FiiO**, undated); launch dates in snippets conflict (2026-09, 2026-12-14); about $340 (snippet); niche |

- **Audiobooks, podcasts:** not mentioned in the guides, spec pages or FAQs
  of any of the three. A retailer suggesting an audiobook app doesn't count.
- **Photos:** no gallery named by FiiO for any of them.
- **Not found:** card file systems, the "NO NAME" disk, playlist paths for
  these models (no m3u FAQ names them), FiiO Music's guide for them, any
  page saying FiiO Music comes installed (the download line is the link).
- **Checked:** a Sonnet verifier read the maker's pages (2026-12-15); the
  download line, the DT11's outputs, the M25's missing Android version and
  the format rows were read again on FiiO's pages.
- **Sources (verifier):** https://forum.fiio.com/note/showNoteContent.do?id=202105071626425774349
  (FiiO Music downloads), https://www.fiio.com/newsinfo/1155829.html (DT11
  launch), https://www.fiio.com/newsinfo/1150532.html (M25 manual link: a
  quick start guide only), https://www.fiio.com/newsinfo/1116254.html (M33
  R2R manual link: the same list).
- **Sources:** https://www.fiio.com/m25_parameters,
  https://www.fiio.com/newsinfo/1151398.html,
  https://www.fiio.com/newsinfo/1150534.html,
  https://www.fiio.com/newsinfo/1150536.html, https://fiio.com/M33R2R,
  https://fiio.com/M33R2R_parameters, https://fiio.com/newsinfo/1116259.html,
  https://www.fiio.com/newsinfo/1116261.html,
  https://moonstarreviews.net/fiio-m33-r2r-review.htm,
  https://www.fiio.com/DT11, https://www.fiio.com/DT11_parameters,
  https://www.fiio.com/newsinfo/1150970.html,
  https://www.fiio.com/newsinfo/1150971.html,
  https://smhn.info/202610-fiio-m25-m25-r2r-japan-release (snippet).
