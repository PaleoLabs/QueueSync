# Astell & Kern (AK OS / Crimson UI): research for its player definition

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (Android card basics, MediaStore, .nomedia, adopted cards); not repeated here.

Labels: **Maker** (maker's site, manual, firmware notice), **Users** (forums, reviews, retailers), **Source code** (named project), **Unknown**.

**Section 16 (2026-12-11) read Astell & Kern's manuals and replaces much of what follows.**

Coverage was thin. Head-Fi, the JRiver forum and manuals.plus blocked fetching (403), the gear4music manual PDFs were too large to fetch, and the Maker's own pages were not read. Treat this as leads. Most playlist facts come from older models (SP1000, SE100, SR15), not the current ones.

## 1. The players in one paragraph

- **Maker (via retailers):** current A&K players run a closed, modified Android with the maker's own UI ("Crimson UI"). There is no Play Store. Streaming apps are added only through the maker's route. **Users:** SE300 runs "Crimson UI on a closed Android system".
- **Maker:** the maker's music app is "AK Player" (name from the manuals; **Unknown** whether the on-screen name differs).
- Chip, Android version per model: **Unknown**.
- Popularity: **Users:** very active Head-Fi threads (the SP3000 thread has 360+ pages). A&K is a premium brand, low volume, high price.

| Model | Year | Internal | Card | Price (launch) | In production |
|---|---|---|---|---|---|
| A&ultima SP3000 | 2022 | 256 GB | 1 microSD, up to 1 TB (maker guidance) | about $3,700 (**Unknown**, not verified here) | Yes (**Users**: still sold; a 2026-05-06 firmware notice exists) |
| A&ultima SP3000M | Nov 2024 | 256 GB | 1 microSD, 1.5 TB max | $2,299 | Yes |
| A&futura SE300 | 2023 | 256 GB | 1 microSD, 1 TB | about $1,899 | Likely yes (**Unknown**) |
| A&norma SR35 | 2023 | 64 GB | 1 microSD, 1 TB | $799 | Likely yes (**Unknown**) |
| KANN Ultra | 2024 | **Unknown** | **Unknown** | $1,600 to $1,800 | **Unknown**: one retailer lists it as end-of-life (**Users**) |
| KANN Max | 2023 | **Unknown** | **Unknown** | $1,300 | **Unknown** |

Not checked at all: other A&futura/A&norma models still sold (SE180, SR25 MKII, SA700, KANN Alpha, KANN Cube). **Unknown** whether they are in production.

## 2. Connecting to a Mac

- **Maker/Users:** the USB port has a setting, Settings > USB Mode. Options: **Media Device (MTP)** (the default; the older manuals called it "USB Drive") and **DAC Input**. There is **no mass-storage mode**. The Mac sees no volume. **Users:** Mac needs Android File Transfer (the maker's manual points to it) or OpenMTP; both are flaky. This is why the card reader is the right route.
- **Source code (libmtp bug tracker #1939):** an SE300 reported USB vendor ID **0x1006** (4102 decimal, iRiver's old ID) and product ID **0x04E1** (1249). libmtp did not recognise it at the time; a fix was queued for 1.1.20.
- **Users (a driver database):** "Astell&Kern USB Audio" appears with VID 0x1006 and PIDs 0x04E3 (1251) and 0x05DD (1501). These are DAC-mode IDs of unnamed models.
- **Source code (freedesktop bug 98989):** old AK Jr uses 0x1006 / 0x043A (1082).
- Manufacturer, product and serial strings for every model: **Unknown**. SCSI strings do not apply (no mass storage).
- **Card in a reader:**
  - **Maker/Users:** format FAT32 (the maker recommends it for stability). exFAT works for some users. The Mac's Disk Utility option "MS-DOS (FAT)" gives FAT32. Cards over 32 GB cannot be formatted FAT32 by Disk Utility in some Mac versions (**Unknown**; check).
  - Partition layout, volume label of a card the player formats: **Unknown**.
  - NTFS, HFS+: **Unknown**.

## 3. Folder layout

- **Users:** copy music into the internal `Music` folder. Putting things in other system folders can make the player misbehave. Videos and corrupt files slow scanning.
- **Users:** the library comes from tags, not folder names, but FAT32 path and name limits still apply.
- **Maker (firmware notice, via Head-Fi):** playlists live in a folder named **`Playlist`** at the root (see section 5).
- Folders the player creates on a card, or system files to avoid: **Unknown**. Assume the standard Android set (see `ANDROID_GENERAL.md`) plus `Android/`.
- Video, photos, e-books: **Unknown** (no folder rules found).

## 4. Music

- **Unknown** in detail. **Maker (SP3000 listing, via search):** the player plays high-resolution files. Specs on the maker's pages were not read, so formats, DSD, sample-rate and bit-depth limits are **Unknown**. Apple Music's ALAC `.m4a` is expected to play (A&K is a hi-res brand); verify.
- **Users:** the scan runs when a card is inserted. A big card takes far longer than on other players (one Head-Fi report). Speed figures: **Unknown**.
- Tags, sort tags, gapless, name length limits: **Unknown**.

## 5. Playlists (the key unknown)

- **Maker (firmware notice, via Head-Fi quoting the A&K team):** old-model firmware (v1.10 per the notice; one poster says 1.11) changed playlist reading. Before it, a playlist file in any folder worked. After it, playlist files are recognised only in a `Playlist` folder at the root. The reason given: streaming apps made `.m3u` files that the player mistook for its own. This named SP1000(M), SE100, SR15 and Open App firmware. **Unknown** whether SP3000, SP3000M, SE300, SR35 or KANN follow the same rule.
- **Users (SE100 thread):** some copied playlists to the root of internal storage and said it worked; this predates the change.
- **Maker (A&K reply to a JRiver user, 2019, secondhand):** playlists must be made in the player and cannot be made by third-party software. This conflicts with the notice above and may be outdated.
- **Users (SA700 thread, search summary):** make an `.m3u`, UTF-8, with paths relative to the SD card root; then move the file to internal storage. SA700 only; unconfirmed.
- **Users (AK Jr, 2015):** the player wanted Linux-style paths; copy the path style from a playlist the player wrote itself.
- **Source code:** none found.
- Whether the player writes its own playlists as files (and where): **Unknown**. Where its playlist database lives: **Unknown**. Encoding, BOM, line endings, `#EXTINF`, limits: **Unknown**.
- Android-level behaviour (MediaStore `.m3u` indexing) is in `ANDROID_GENERAL.md`; A&K's own app seems to ignore it.

## 6. Album art
**Unknown.** Embedded art is expected to work. Folder file names, size limits, progressive JPEG: **Unknown**.

## 7. Audiobooks
**Unknown.** No A&K audiobook mode or `.m4b` handling found.

## 8. Podcasts
**Unknown.** Nothing found.

## 9. Video
**Unknown.** **Users** advise removing video files from the music folders because they slow scans, which suggests the player has no video features. Verify.

## 10. Photos
**Unknown.**

## 11. Other

- **AK File Drop (Maker via Moon Audio and Bloom Audio):** a Wi-Fi FTP server on the player. Turn on at Settings > Network Settings > AK File Drop. The screen shows an address, port (1212 in one guide) and login (default admin / admin, per Users). Finder does not work reliably on a Mac; FileZilla does. Files go into `Music`. **Users:** an older guide says it works only with internal memory, not the card; this is **Unknown** for the current models. This is a possible route for QueueSync to someday offer, but only after a device check.
- Lyrics, play counts, ratings written back to files: **Unknown**.
- Wi-Fi, Bluetooth (receiver and transmitter on SR35), streaming apps: present (**Users**).

## 12. Firmware

- **Maker:** notices at astellnkern.com/en/support/notice.php. An SP3000 firmware update notice dated 2026-05-06 and a postponement notice dated 2026-05-27 exist (read from search summary only).
- **Users:** SP3000 firmware 1.37CM mentioned in the Head-Fi thread; KANN Ultra latest is 1.51 per a retailer. Dates: **Unknown**.
- Update method (OTA over Wi-Fi or file from the maker's site) and the place to read the version: **Unknown**. Custom firmware: none known.

## 13. What this means for QueueSync

- A&K gives Macs no drive over USB. A card reader is the only supported route. This is strong support for #69.
- Recognise a card by layout only; **Unknown** what A&K leaves on it. Use the generic Android base from `ANDROID_GENERAL.md` and ask the owner for the model.
- Music: put files under `Music/` with embedded art. Format the card FAT32 (maker advice), or exFAT if the owner insists.
- Playlists: do not write them until tested. If they work, they probably need a `Playlist/` folder at the card root (old-model rule) and may need the internal-storage copy. Default playlists off for this definition.
- Audiobooks, podcasts, video, photos: off until checked.
- One shared definition for all current A&K Android models is plausible (same OS family), with per-model card limits (1 TB, 1.5 TB).
- Don't touch `Android/`, `LOST.DIR/`, or any `.db` the player makes.

## 14. Device checklist

- [ ] Does the card hold music written by a Mac, and does a scan find it? How long?
- [ ] Which folder holds playlists on an SP3000, SP3000M, SE300, SR35? Is the `Playlist` root folder rule still true?
- [ ] Does an `.m3u` with relative paths, UTF-8, LF line endings import? Do `.m3u8`, BOM, `#EXTINF` matter?
- [ ] Does the player write playlists to files? Where?
- [ ] Formats: ALAC, AIFF, DSD, FLAC, MP3, AAC, Opus. Max rates.
- [ ] Which tags (album artist, disc, compilation, sort) does AK Player use?
- [ ] Art: embedded size limits, `cover.jpg`, progressive JPEG.
- [ ] Audiobooks: `.m4b`, chapters, resume. Podcasts, video, photos, lyrics.
- [ ] Card file system the player creates; partition table; volume name; leftovers (`LOST.DIR`, etc.).
- [ ] Does File Drop write to the card? Port and login on current firmware?
- [ ] USB IDs, manufacturer/product/serial strings for each model (`system_profiler SPUSBDataType`).
- [ ] Production status: SE300, SR35, KANN Ultra, KANN Max, SE180, SR25 MKII, SA700.
- [ ] Android version and chip per model; firmware versions; how to read the version.
- [ ] Do `._*` and `.DS_Store` appear as tracks?

## 15. Sources

https://manuals.plus/astell-kern/sp3000-digital-audio-player-manual
https://bloomaudio.com/blogs/articles/how-do-i-get-music-onto-my-astell-kern-dap
https://moon-audio.com/how-to-astell-kern-file-drop
https://www.moon-audio.com/usb/android.html
https://sourceforge.net/p/libmtp/bugs/1939/
https://bugs.freedesktop.org/show_bug.cgi?id=98989
https://treexy.com/products/driver-fusion/database/sound-video-and-game-controllers/astellandkern/usb-audio/
https://www.head-fi.org/threads/astell-kern-se100-a-futura-impressions-reviews.882806/post-15335832
https://www.head-fi.org/threads/astell-kern-sa700-past-meets-present.917813/page-22
https://www.head-fi.org/threads/astell-kern-sr15-a-norma-impressions-reviews.885313/page-42
https://www.head-fi.org/threads/astell-kern-a-ultima-sp3000.965000/page-79
https://www.head-fi.org/threads/astell-kern-kann-ultra.970473/post-18479213
https://yabb.jriver.com/interact/index.php/topic,122972.0.html
https://www.astellnkern.com/en/support/notice.php
https://headphonezone.in/products/astell-kern-a-futura-se300
https://www.stuff.tv/hot-stuff/astellkern-anorma-sr35-brings-quad-dac-clarity
https://www.headphonezone.in/products/astell-kern-a-ultima-sp3000m
https://www.headphonezone.in/products/astell-kern-kann-ultra
https://www.whathifi.com/news/astell-and-kern-claims-that-its-latest-premium-portable-player-is-the-worlds-finest

## 16. Re-check, 2026-12-11 (every manual)

**The manuals of all 26 models named were opened from the maker's download
page and searched:** SP1000, SP1000M, SP2000, SP2000T, SP3000, SP3000M,
SP3000T, SP4000, SP4000T, SE100, SE180, SE200, SE300, SA700, SR15, SR25,
SR25 MKII, SR35, KANN, KANN CUBE, KANN ALPHA, KANN MAX, KANN ULTRA, PD5 (from
a seller's copy), PD10 and PD20. Older models (AK70, AK240, AK300, AK380 and
so on) weren't read, so they aren't named.

- **Android:** the FAQ says every model but the first generation (AK100,
  AK120, AK Jr) is "Android OS". The SP4000, SP4000T, PD5 and PD20 manuals
  have the Play Store. Notices of April and May 2026 bring "Full Android OS"
  to the SP3000 series, so §1's "no Play Store" is out of date. "Crimson UI"
  isn't in anything from the maker. Only the SP4000T's Android version (15)
  is stated.
- **Formats:** every manual lists WAV, FLAC, WMA, MP3, OGG, APE, AAC, ALAC
  and AIFF. All six of QueueSync's play.
- **Card:** one microSD slot; the first KANN also has a full-size SD slot.
  Up to 2 TB (PD10, PD20), 1.5 TB (SP3000M, SP3000T, SP4000, SP4000T, PD5),
  1 TB (SP3000, SP2000T, SE180, SE200, SE300, SA700, SR25, SR25 MKII, SR35,
  KANN ALPHA, MAX, ULTRA), 512 GB (SP2000, KANN CUBE), 400 GB (SP1000M,
  SE100, SR15), 256 GB (SP1000, KANN). FAT32 is recommended; exFAT isn't
  mentioned, apart from a KANN FAQ that says to reformat it as FAT32.
- **USB:** "Media Device (USB Drive)" by default, in manuals old and new.
  "Device appears as a removable drive" is loose wording: they tell Mac
  owners to check the MTP program is installed. Card reader only.
- **Scan:** Settings › System Reset › **Initialize Media Scan** in 24 manuals.
  KANN: System Restore › Database Initialization. SP1000: System Restore › DB
  Restore. Scanning when a card goes in isn't in any manual; it's owners only.
- **Playlists, off:** no manual, and no firmware post found, says anything
  about playlist files. The `Playlist` folder notice (§5) isn't on the
  maker's site. Seen only as search summaries: an SR25 MKII owner's `.m3u`
  files showed from a `playlists` folder on the card, and blank from internal
  memory; an SA700 guide wants them in internal memory, with paths from the
  card's top. One file can't suit all of those.
- **Covers:** not in any manual. bliss's guide: embedded, or `cover.jpeg` or
  `folder.jpeg`; embedded isn't read in WAV or AIFF.
- **AK File Drop:** port 1212 and the login aren't in the manuals; the
  address, ID and password are shown on the screen.
- **Not in any manual:** a required music folder, `.m4b`, resume, limits,
  `._` files.

Sources: https://www.astellnkern.com/en/support/download.php,
https://www.astellnkern.com/en/support/faq.php,
https://www.astellnkern.com/en/support/notice.php,
https://www.moon-audio.com/cdn/shop/files/PD5_instruction_book_ENG.pdf,
https://www.blisshq.com/music-library-management-blog/2019/03/12/astell-kern-album-art
