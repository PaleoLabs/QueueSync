# HiBy Android players: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (read that first; not repeated here). HiBy OS comparison: `HIBY_R1.md`.

Labels: **HiBy** (maker site, guide.hiby.com, store blog), **Users** (reviews, Head-Fi), **Source code**, **Unknown**.

Research was cut short by a usage limit and then kept economical. The last ~9,000 characters of HiBy's Android-app guide were not read. Treat model sections as leads. Nearly all card, folder and playlist-folder details are **Unknown**.

## 1. Shared facts

### The platform
- **HiBy:** these players run "open" Android (Android 12 on R4, R6 III, R6 Pro II, R8 II; Android 13 on M300) on a Snapdragon 665 (RS6: 660), with HiBy Music as the player app. Users can add Poweramp, UAPP, Neutron and others.
- HiBy's non-Android line (R1, R3 Pro II etc.) runs HiBy OS (Linux). Do not share a definition with those.

### Connecting to a Mac
- **HiBy (R6 III manual):** default over USB is **MTP** ("File transfer" in the notification shade); a Mac needs Android File Transfer. HiBy's MTP guide also suggests Open MTP on macOS.
- **HiBy:** a generic "MassStorage" guide exists and says exFAT is best for Mac. It names no model and gives no steps, so no Android HiBy model is confirmed to offer mass storage. **Unknown.**
- **Users:** an R6 Pro owner said macOS did not see the player at all over USB (so no drive).
- Conclusion: use the microSD in a card reader. Internal storage is not reachable without MTP.
- **USB IDs:** HiBy's vendor ID is `0x32BB` (also seen on HiBy USB Audio, PID `0x0004`, a Windows driver listing, model not stated). Product IDs, strings and SCSI strings for the Android models: **Unknown**. Android in MTP mode shows no SCSI disk anyway. No lsusb dump found.
- **HiBy (store/spec):** cards up to 2 TB. File system formatted by the player: **Unknown**; general Android rules apply (portable exFAT/FAT32; adopted is unreadable, see general note).

### HiBy Music app (Android)
Source: HiBy's Android app guide (first 100,000 characters).
- **Scan:** "Scan all" covers internal and external storage; "Specify folder scan" does one folder. Scanning fills the app's own library database (not MediaStore, **Unknown**). Rescan to show removed songs again.
- **Scan filters:** skip files under 500 KB and under 60 seconds, **both on by default**. Short tracks (intros, skits, interludes) will be missed. MQA detection is off by default and slows scans.
- **Playlists:** the app imports playlists with **relative or absolute paths**. A relative playlist and its songs must be in the same folder (**HiBy** wording; unclear if it means subfolders work). An absolute playlist needs the same folder structure as where it was exported. A setting makes scanning **create playlists from `.m3u` files**; it is **off by default**.
- Playlist names: 20 characters at most (**HiBy**), possibly truncating long Apple Music names.
- **Users (Head-Fi, M300):** import by hand: Playlists, Import, pick the file (one user kept files in a `HiBymusic` folder on the card). Another reported copying m3u files into `Music/Playlists` failing on the M300. **Users:** relative paths are what worked for them.
- **Not like HiBy OS:** there is no `playlist_data` folder in any Android source found. **Unknown** whether the app ever looks for one. Where the app stores its own playlists: **Unknown** (probably internal database); the guide does not say.
- Suggested for QueueSync: relative `.m3u` (UTF-8) in a plain folder, plus a note telling the owner to import (or turn on the scan setting). BOM, CRLF, `.m3u8`, `#EXTINF`: **Unknown**.
- **Album art (HiBy):** order is a cover the user chose, then embedded art, then an image with the song's name in its folder, then a folder image named like front, cover, folder or back. `cover.jpg` works. Size limits: **Unknown**. The app can fetch covers and lyrics online (mobile data, Wi-Fi only, or off).
- **Lyrics:** the guide mentions a lyrics view and online lookup, not `.lrc` files. **Unknown.**
- **Audiobooks / m4b:** not mentioned. Resume position: **Unknown**. Use `Audiobooks/` (Android 10+) as in the general note.
- **Play counts:** none; only a "Recently Played" list. Nothing on the card.
- **Folder view:** "Filter non-song folders" hides empty-looking folders if enabled before a scan.

## 2. Models

| Model | Android | Chip / RAM | Internal | Card | Price | Production |
|---|---|---|---|---|---|---|
| M300 | 13 (**HiBy** spec; first units reported 10-ish? **Unknown**) | SD665 / 3 GB (128 GB model 4 GB) | 32 GB (also 128 GB in Japan) | 1 slot, 2 TB | about $160-200 | Yes (**Users**); 2024 |
| R4 | 12 | SD665 / 3 GB | 32 GB | microSD, 2 TB (slot count **Unknown**) | $249 | Yes (**Unknown** if current); Japan sale 2024-06-28 |
| R6 III (Gen 3) | 12 | SD665 / 4 GB | 64 GB | 1 slot, 2 TB | $439-499 | Original 2023; "2025" edition with different DACs sold |
| R6 Pro II | 12 | SD665 | **Unknown** | microSD, 2 TB (**Users**) | $699-749 | 2023; 2025 edition sold |
| R8 II | 12 | SD665 / 8 GB | 256 GB | **Unknown** | $1,999 | Yes (**Users**) |
| RS6 | **Unknown** | SD660 / 4 GB | 64 GB | **Unknown** | **Unknown** | **Unknown** |
| RS8 (original) | **Unknown** | **Unknown** | **Unknown** | **Unknown** | **Unknown** | **Unknown** |
| RS8 II | 13-based "HiByOS" (**Users**) | QCS8550 / 16 GB | 512 GB | **Unknown** | **Unknown** | New: Japan 2026-02 |

Other facts:
- R6 Pro MAX appeared 2025-05 (**Users**/press); specs not researched. Likely same family as R6 Pro II.
- RS8 II's "HiByOS" may differ from the HiBy OS Linux of the R1. **Unknown** whether it is Android in practice.
- USB IDs for all models: **Unknown** (see section 1).
- Popularity: R4, M300 and R6 III have long Head-Fi threads (**Users**). The R6 III thread runs past 119 pages.

## 3. What this means for QueueSync
- One shared Android HiBy definition on top of the general Android base. Music under `Music/`, relative `.m3u` for playlists, `cover.jpg` plus embedded art.
- Playlists need a manual import (or the off-by-default scan option). Warn owners. Do not assume `playlist_data`.
- Warn about the default scan filters (under 60 s or 500 KB skipped).
- Recognition by card layout only (`Android/` plus default folders); ask the owner which HiBy.
- Not for the R1/R3 Pro II/R5-type HiBy OS definition. Those use `playlist_data`.
- Video, photos, e-books, lyrics, audiobooks: **Unknown**; leave off until checked.

## 4. Device checklist
- [ ] Does any Android HiBy model offer USB mass storage? USB IDs and strings (`lsusb`, `system_profiler SPUSBDataType`) in MTP mode.
- [ ] Where HiBy Music stores its own playlists; does it read `playlist_data` or `Music/Playlists`?
- [ ] Does the "create playlists from m3u" scan setting work from the card? Relative path from a subfolder? BOM, CRLF, `.m3u8`, forward slashes, `#EXTINF`?
- [ ] Is the 20-character playlist-name limit enforced on import?
- [ ] Does the 60 s / 500 KB filter drop tracks? Do ALAC and AAC `.m4a` from Apple Music play?
- [ ] Card format the player creates (file system, partition table, volume name).
- [ ] Does HiBy Music flag `.m4b` as an audiobook and remember position? Does it read `.lrc`?
- [ ] Card slots and Android version on RS6, RS8, R8 II, R6 Pro II; RS8 II OS; M300 Android version.
- [ ] Which models are still in production.
- [ ] Read the unread part of the HiBy Android app guide.

## 5. Sources
https://guide.hiby.com/en/docs/guides/hibymusic/hibymusic_android_guide
https://guide.hiby.com/en/docs/guides/usb/massstorage
https://guide.hiby.com/en/docs/guides/usb/mtp
https://guide.hiby.com/en/docs/products/audio_player/hibydigital_m300/spec
https://guide.hiby.com/ko/docs/products/audio_player/hiby_rs6/spec
https://cdn.shopify.com/s/files/1/0153/8863/files/Headphone-Zone-HiBy-R6-III-User-Manual.pdf
https://www.head-fi.org/threads/hiby-digital-m300-android-digital-audio-player-the-gen-z-music-player-discussion-thread.970428/page-52
https://www.head-fi.org/threads/hibymusic-android-and-ios-music-player-bit-perfect-usb-output-network-and-dropbox-streaming.756884/page-26
https://www.head-fi.org/threads/hiby-r6-pro-any-mac-users-own-this.920976
https://www.head-fi.org/threads/hiby-r6-iii-gen-3-android-digital-audio-player-dual-es9038q2m-class-a-ab-amplification-switch-snapdragon-665-open-android-12-os-dsd512-pcm768.966817
https://www.head-fi.org/threads/new-hiby-r4.972253/page-8
https://store.hiby.com/blogs/hiby-r8-ii-a-flagship-evolved/hiby-r8-ii-a-flagship-evolved
https://headfonics.com/hiby-r6pro-ii-2025-review/
https://thehificat.com/blogs/news/hiby-r6-pro-ii-2025-review
https://www.notebookcheck.net/HiBy-RS8-II-portable-DAP-promises-top-notch-audio-performance-for-discerning-high-resolution-music-enthusiasts.1157974.0.html
https://news.kakaku.com/prdnews/cd=pc/ctcd=0130/id=153730/?lid=k_prdnews
https://av.watch.impress.co.jp/docs/news/2087322.html
https://www.drivermax.com/HiBy-USB-Audio-HiBy-USB-VID-32BB-PID-0004-4_86_0_18207-2020-10-15-4537973-driver.htm

## Re-check, 2026-12-10 (before writing the definition)

HiBy's Android app guide and spec pages read again; these settle or correct
the sections above:

- **Card (HiBy specs):** one microSD slot on every model (2 TB; the RS6
  states no maximum), FAT32, exFAT and NTFS.
- **Android (HiBy specs):** 12 on the R4, R6 III, R6 Pro II, R6 Pro MAX,
  R8 II and RS8; 13 on the M300 and **RS8 II** (so it's Android, not HiBy
  OS); 9 on the RS6.
- **Formats (HiBy specs):** MP3, AAC, Apple Lossless (384 kHz), AIFF, FLAC, WAV.
- **Covers (HiBy):** chosen by hand, then embedded, then a picture named
  like the song, then front, cover, folder or back.
- **Playlists (HiBy):** relative and absolute paths import; a relative
  playlist "must be in the same folder" as its songs. Owners report relative
  paths work, so the definition puts playlists at the top of the card, above
  Music. The 20-character limit is for playlists made in the app.
- **Scan (HiBy):** by hand; the 500 KB and 60-second filters are on at first.
- **Resume (HiBy):** "Song Breakpoint Memory" reopens the last file where it
  stopped; nothing on a place per file, so audiobooks and podcasts stay off.
- **Not found:** `.m3u8`, encoding and line endings, `.m4b`, models still
  sold. The R6 III manual (PDF) wasn't read.

## Manuals read, 2026-12-11

Closes the gap above: the R6 III's PDF, and HiBy's online manuals
(https://guide.hiby.com/en/docs/products/audio_player) for all nine models
and the R4 EVA and MIDI, R6 III 2025 and Ultimate, R6 Pro II 2025 and R6 Pro
MAX Titanium. **Nothing to correct.**

- **Same on every model:** one microSD slot, up to 2 TB, FAT32, exFAT and
  NTFS; a first scan with Start Scan in HiBy Music; MTP over USB, with a
  third-party app on a Mac. Android versions are as in the spec pages.
- **Not in them:** playlists, covers, audio formats, resume. Those stay from
  HiBy Music's own guide and the spec pages.
- **Newer Android model, not defined:** the HiByDigital M500 MIKU (Android 14).

## HiByDigital M500 MIKU, 2026-12-15

For "Newer Android players: add the FiiO M25, M33 R2R, DT11 and HiBy M500
MIKU" (#215). Read: HiBy's online manual, spec and firmware pages for it,
and the rest of HiBy Music's Android guide (to its end, which closes the
"unread part" gap above). HiBy's store page couldn't be opened.

- **What it is (HiBy):** "Based on Android14 system", Snapdragon 680, 4 GB
  and 64 GB, Wi-Fi and 4G versions (firmware listed apart). A Hatsune Miku
  edition with a themed HiBy Music (**Users**). On sale from late 2025
  (**Users**, snippets); HiBy's global store sells it, about $309 (snippet).
  No plain "M500" found: HiBy's guide lists only the M500 MIKU; its store
  page is titled "hiby digital m500" (snippet).
- **Card (HiBy manual and spec):** one microSD slot, "up to 2TB", FAT32,
  exFAT and NTFS. MBR or GPT: seen once, not found again by the verifier. On
  the 4G model the SIM shares the slot (**Users**, one review).
- **App (HiBy manual):** HiBy Music, first scan with Start Scan, as on the
  other models. Android, not the Linux HiBy OS.
- **Formats (HiBy spec):** lossy "MP3, OGG, WMA, AAC and other formats";
  lossless Apple Lossless, FLAC, WAV and AIFF (and DSD up to 256).
- **Mac (HiBy manual):** MTP, PTP or no data; a third-party app such as
  OpenMTP on a Mac. No mass storage.
- **Audiobooks, podcasts:** not in its manual, spec or firmware notes, nor
  anywhere in HiBy Music's Android guide.
- **Photos:** no gallery named by HiBy. Screen 640 × 1280 (HiBy spec) but
  1280 × 720, 5 in, in two reviews: unsettled.
- **Popularity:** reviews (Moonstar, AV Watch, Frieve, Headfonics); no
  Head-Fi thread found. A niche collector's edition, sold worldwide. HiBy's
  store says the Hatsune Miku licence period ends 2026-12-31, so sales may
  stop then (**HiBy** store).
- **Checked:** a Sonnet verifier read the maker's pages (2026-12-15); the
  spec rows were read again on HiBy's page.
- **Sources:**
  https://guide.hiby.com/en/docs/products/audio_player/hibydigital_m500miku/guide,
  https://guide.hiby.com/en/docs/products/audio_player/hibydigital_m500miku/spec,
  https://guide.hiby.com/en/docs/products/audio_player/hibydigital_m500miku/firmware,
  https://guide.hiby.com/en/docs/guides/hibymusic/hibymusic_android_guide,
  https://av.watch.impress.co.jp/docs/news/2070476.html,
  https://moonstarreviews.net/hiby-digital-m500-x-hatsune-miku-review/,
  https://audioreview.frieve.com/products/en/hiby-m500-hatsune-miku-edition/.
