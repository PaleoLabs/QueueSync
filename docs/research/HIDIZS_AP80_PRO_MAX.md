# Hidizs AP80 Pro Max: research for its player definition

Researched 2026-12-05. For "Hidizs AP80 Pro-X player" (#74), as the
Pro-X's successor. No one on the project has one: every fact here is 🔶
until a device check. Each answer is labelled:

- **Hidizs** — Hidizs's own download center, firmware notes, product page,
  and its user manual (PDF linked from the download center, 22 pages in
  Chinese, English and Japanese; read 2026-12-09, English pages 9–15).
- **Users** — reviews (Moonstar, Pragmatic Audio, SoundPhile, Mobile
  Audiophile, The Gadgeteer) and forums; HiFi Oasis's database counts here.
- **HiBy (family)** — HiBy's docs for its own X1600E players (R1, R3 Pro
  II). Hidizs runs HiBy OS, so these are likely but **not confirmed** for
  this player.
- **Unknown** — nothing found; on the device checklist below.

## How it compares with the AP80 Pro-X and the HiBy R1

The Pro Max shares its **platform with the HiBy R1**, and only its name
and Hidizs's habits with the Pro-X.

| | AP80 Pro-X | **AP80 Pro Max** | HiBy R1 |
|---|---|---|---|
| Chip | Ingenic X1000 | **Ingenic X1600E** | Ingenic X1600E |
| OS | HiBy OS 3.0 | HiBy OS (Linux), version not given | HiBy OS, Linux 4.4 |
| Wi-Fi / AirPlay | no | **yes** (2.4 GHz) | yes |
| Card | microSD ≤ 512 GB | microSD ≤ 2 TB | microSD ≤ 2 TB |
| Internal storage | none | none | none |
| Library limit | 20,000 (owner) | 50,000 (HiFi Oasis) | 5,800 (HiBy FAQ) / 50,000 (review) |
| M3U | `.m3u` only, `playlist_data` | `.m3u`, `playlist_data`, relative paths (HiFi Oasis) | `.m3u`/`.m3u8`, `playlist_data`, relative or `a:\` |
| Firmware file | `update.upt`, card root | `update.upt` from Hidizs (download center) + OTA | `r1.upt` + OTA |
| USB ID | not found | not found | `0x32BB:0x0101` (✅ device) |
| Custom firmware | none | Rockbox and Oasis Core "in development" | Sonix (released), Rockbox experimental |

**Shared with the R1 (likely, same chip and OS):** `playlist_data` and its
path styles, the library-scan setting (auto/manual), the e-book reader,
OTA plus `.upt` card updates, exFAT, no partition table worries, cover
rules. **Shared with the Pro-X (Hidizs habits):** the `update.upt` file
name, the download center, the *USB mode* setting with a **storage**
choice, Hidizs-not-HiBy branding (so the USB strings may differ from
HiBy's). **Not shared with the Pro-X:** chip, kernel, Wi-Fi, card size,
library size. So a definition starts from the R1's, not the Pro-X's.

## The player in one paragraph

A small (2.95-inch, 360×640) touchscreen player made with Linsoul,
running **HiBy OS** (Linux) on an **Ingenic X1600E** with two ES9219C DACs
and 64 MB RAM (Users: Moonstar, HiFi Oasis). **No internal storage**: one
microSD slot, up to **2 TB** (Users). Wi-Fi 2.4 GHz (AirPlay receiver,
DLNA, Tidal, Qobuz, HiByLink), Bluetooth 5.1 both ways (LDAC, aptX, UAT).
Kickstarter 2025-10-09 to 10-29 (Notebookcheck, Kicktraq); general retail
from **2026-03-20** (BCN Retail). **Still in production: yes** — Hidizs
sells it at **$189** (was $239), with a $299 limited copper edition (999
units) and an MS3 bundle. Popularity: widely reviewed (Headfonics, Moonstar,
SoundPhile, Pragmatic Audio, Mobile Audiophile, Irish Examiner, The
Gadgeteer, Head-Fi showcase), and HiFi Oasis tracks it. No dedicated
Head-Fi thread found; owners post in the long AP80 family thread.

## Hidizs's manual (read 2026-12-09)

What it settles, and what it doesn't. It says nothing about playlists,
covers, formats, folders or the library limit.
- **USB storage:** *System Settings → USB Device Mode → Storage*, then
  connect; "Safe Eject" before unplugging. (The Windows section says
  *System Settings → USB Mode*; the Chinese text uses "USB设备模式",
  USB device mode, in both places but one.) *Audio* turns it into a
  USB sound card instead.
- **Library scan:** needed the first time a card goes in and when cards
  are switched: *Music → Song Scan*, or *Playback Settings → Scan Music →
  Auto*. The player also offers a scan on first use.
- **Firmware:** `update.upt` from Hidizs, in the root of a **FAT32**
  card, then *System Settings → System Upgrade*; battery above 30%; don't
  power off. (So an exFAT card may not take an update.)
- **Songs it can't decode** are skipped.
- **Recovery:** hold power 10 s to force it off; *System Settings →
  Restore Factory Settings*.
- **Screen:** "2.95-inch (480X640)" in English, 360×640 in Chinese and
  in reviews.
- **Wi-Fi transfer:** a web page on the player (port 4399) takes songs
  over Wi-Fi. Not something QueueSync uses.
- No MTP, audiobook, podcast, video or photo mode is mentioned.

## Answers

### 1. Connecting to a Mac
- **Users (SoundPhile, Z Reviews):** settings have a **USB mode** choice:
  storage or DAC (input/output), plus a USB current limit.
  **Hidizs (manual):** *System Settings → USB Device Mode → Storage*.
- **Users (Moonstar):** USB-C does data transfer, USB DAC, S/PDIF out.
  Mass storage; **no source mentions MTP**.
- **USB vendor ID, product ID, manufacturer/product/serial strings, SCSI
  disk strings: Unknown.** HiBy's X1600E players use `0x32BB` (R1
  `0x0101`); the Pro Max may too, with its own product ID and disk string
  (R1's is "R1 U-DISK"). Hidizs ships its own Windows USB Audio 2.0
  driver, which hints its own audio IDs, but nothing says so. Device check.
- **File systems: Unknown for this model.** HiBy (family): FAT32, exFAT,
  NTFS, MBR or GPT; exFAT for Macs. The R1 card was exFAT with no partition
  table. Old AP80 owners: exFAT fine for music, FAT32 needed for some
  firmware updates.
- **Drives shown:** one (card only). Volume name: the card's label.
- **macOS quirks: Unknown.** The R1 needed firmware 1.2 to fix Mac USB
  read/write; whether the Pro Max had a similar bug is not known. Old
  AP80 owners saw the card drop during big USB copies and prefer a card
  reader.

### 2. Folder layout
- **Users (HiFi Oasis):** playlists in **`playlist_data`** at the card root.
- **Hidizs:** firmware `update.upt` in the card root.
- **HiBy (family):** `screensavers/`, `radio.txt` (Pro Max V1.2 added
  internet radio, so likely). **Users (SoundPhile):** a "dynamic cover"
  screensaver uses pictures from the card; folder **Unknown**.
- Where the library database lives, hidden folders, `._*` handling:
  **Unknown**.
- Music can go anywhere; the library scans the card (folder choice
  **Unknown**).

### 3. Music
- **Users (HiFi Oasis):** MP3, WAV, APE, FLAC, DSF, DFF, ISO, CUE, WMA,
  OGG, AAC, **Opus**, AIFF; DSD256, PCM 32-bit/384 kHz, MQA 16×. Mobile
  Audiophile adds **ALAC**. So all five formats Apple's apps give, on
  paper; `.m4a` (AAC and ALAC) not confirmed on a device.
- **Gapless:** yes (HiFi Oasis, Mobile Audiophile).
- **Browse:** Music › All, Files, Albums, Artists, Genres, **Album
  Artist** (Mobile Audiophile), so it reads album artist. Folder browsing
  and "play through folders" (SoundPhile). **Hidizs V1.1:** tracks in
  Artist › Album follow album order (so track/disc numbers are read).
  **V1.2:** "optimized artist and album sorting" (sort tags? **Unknown**).
- **Library scan:** auto or manual (SoundPhile). Speed varies: about 30
  minutes for 512 GB (SoundPhile) vs under a minute for 1 TB (Moonstar).
- **Limits:** library up to **50,000 tracks**, none in the file browser
  (HiFi Oasis). A SoundPhile reader reports a loop with very large
  libraries.
- Tag versions (ID3v2.3/2.4, MP4), compilation flag, path/name length,
  characters it can't show: **Unknown**.

### 4. Playlists
- **Users (HiFi Oasis):** M3U, in `playlist_data`, paths **relative to
  the playlist file**. `.m3u8`: not mentioned (the Pro-X has none; the R1
  has it).
- **Users (Pragmatic Audio):** an `.m3u` in the card root was found and
  loaded by itself (used for radio stream URLs).
- **Users (Mobile Audiophile):** a star icon opens playlists, favourites,
  recently played and added; so it makes its own playlists. Where it
  saves them: likely `playlist_data` (Pro-X and R1 do); **Unknown**.
- **HiBy (family):** UTF-8 with BOM recommended, backslashes or `a:\`
  drive letter, no limits. Not confirmed here.
- Encoding, line endings, slashes, `#EXTINF`, automatic load: **Unknown**.
- **Old AP80 owners:** the player had to create `playlist_data` itself;
  a hand-made folder failed. Check on the Pro Max.

### 5. Album art
- **Users:** art on Now Playing and as a screensaver; art takes a moment
  to appear (Mobile Audiophile).
- File names, size limits, progressive JPEG: **Unknown**. HiBy (family):
  embedded, then `cover`/`folder`/`front` `.jpg/.png/.bmp`, ≤1024 px in
  the manual. Pro-X owners: `cover.jpg` works, shrink big art. 500 px
  `cover.jpg` is the safe guess.

### 6. Audiobooks
- No audiobook mode, `.m4b` support or per-book resume found. The "Books"
  tile is the e-book reader. **Off.** (HiFi Oasis mentions audiobooks only
  through community firmware.)

### 7. Podcasts
- No podcast mode found. **Off.**

### 8. Video
- No video playback mentioned anywhere. **Off** (no source says it can't).

### 9. Photos
- No photo viewer. Pictures are used only for the screensaver (SoundPhile).
  **Off.**

### 10. Other
- **E-books:** "Books" tile; TXT and PDF, font size, night mode (Moonstar);
  database or file browsing (SoundPhile). Folder **Unknown**.
- **Lyrics:** **Unknown** for the Pro Max. Pro-X: `.lrc` only, no
  scrolling (one review).
- **Play counts / ratings written to a file:** none found ("recently
  played" is kept by the player, location **Unknown**).
- **Wi-Fi/Bluetooth/streaming:** AirPlay receiver, DLNA, Tidal, Qobuz,
  internet radio (V1.2), HiByLink; no Spotify or Apple Music.

### 11. Firmware
- **Hidizs (download center):** **V1.1** (AirPlay stability, fewer
  reboots, lower standby drain, Soundfield, album order in Artist view)
  and **V1.2** (Bluetooth stability, time zones, artist/album sorting,
  PEQ to 20 Hz, internet radio). No dates. Downloads are Google Drive
  folders. Early first-batch units got a separate PEQ firmware.
- **HiFi Oasis:** latest 1.2, checked 2026-11-30.
- **Update:** OTA over Wi-Fi (Moonstar), or `update.upt` in the root of a
  FAT32 card, then *System Settings → System Upgrade* (Hidizs manual;
  one reviewer's OTA always failed, the offline file worked).
- **Version:** likely under *About* (home tile); exact screen **Unknown**
  (the manual doesn't say).
- **Custom firmware:** none released. HiFi Oasis lists a **Rockbox** port
  and its own **Oasis Core** interface as "in development" for the Pro
  Max. Neither meets the #72 bar. Sonix (R1/R3 Pro II) has no Pro Max
  build.
- **Manual:** Hidizs links a PDF on Google Drive (about 100 MB, 22
  pages); read 2026-12-09, see "Hidizs's manual" above.

## What this means for QueueSync

- **Start from the R1 definition**, not the Pro-X's: same chip, OS family,
  card size and (probably) playlist rules.
- **Recognition:** needs USB IDs from a device. If it reports `0x32BB`
  the product ID or disk string must tell it from the R1/R3 Pro II.
  Connect steps: "USB mode: Storage".
- **Storage:** exFAT, card only, one drive.
- **Music:** on; all five Apple formats (🔶 `.m4a`). A 50,000-track
  warning at most.
- **Playlists:** likely on: `.m3u` in `playlist_data`, relative paths,
  UTF-8 with BOM. `.m3u8` off until checked. Replace only QueueSync's own
  files (the player saves its own there too).
- **Covers:** `cover.jpg` at 500 px.
- **Audiobooks, podcasts, video, photos:** off.
- **Reserved:** `update.upt`, `playlist_data` (shared), `screensavers`,
  `radio.txt` (if present), the e-book folder.
- **Siblings:** none share a definition directly. The R1 and R3 Pro II
  share the platform; the Pro-X shares only the brand.

## Device checklist

1. Vendor:product ID, manufacturer/product/serial
   strings, SCSI disk vendor/product in Storage mode.
2. Card exFAT formatted by macOS: read? Partition table hidden like the
   R1? Any Mac read/write bug on 1.2?
3. Playlists in `playlist_data`: relative vs `a:\`, `/` vs `\`, BOM,
   CRLF/LF, `#EXTINF`, `.m3u8`; loaded automatically or by hand? Does a
   Mac-made `playlist_data` work?
4. Library scan: automatic after unplug? Which folders?
5. ALAC and AAC `.m4a` play; album artist, disc number, compilation, sort
   tags.
6. `cover.jpg` (500 px) shown; other names read.
7. Folders the player creates; where the library database is; `._*`
   files listed as songs?
8. Lyrics (`.lrc`, embedded); e-book folder; `.m4b` plays as a song?
9. Firmware version screen.

## Sources
- Hidizs download center (V1.1, V1.2, manual link): https://www.hidizs.net/pages/download-center
- Hidizs product page: https://www.hidizs.net/products/hidizs-ap80-pro-max-all-in-one-hi-res-streaming-music-player
- HiFi Oasis database: https://www.hifioasis.com/?p=13967
- HiFi Oasis custom firmware list: https://www.hifioasis.com/?p=16366
- HiFi Oasis Oasis Core project: https://www.hifioasis.com/?p=16362
- Moonstar review: https://moonstarreviews.net/hidizs-ap80-pro-max-review/
- Pragmatic Audio review: https://www.pragmaticaudio.com/reviews/2025/10/hidizs-ap80-pro-max/
- SoundPhile review: https://www.soundphilereview.com/reviews/hidizs-ap80-pro-max-review-52244/
- Mobile Audiophile review: https://mobileaudiophile.com/reviews/hidizs-ap80-pro-max-review/
- The Gadgeteer review: https://the-gadgeteer.com/2025/10/14/hidizs-ap80-pro-max-hi-res-music-player-review-so-small-but-packed-with-audio-goodies/
- Z Reviews (Hidizs blog): https://www.hidizs.net/blogs/ap80-pro-max-review/hidizs-ap80-pro-max-review-z-reviews
- Headfonics review (403, search snippets only): https://headfonics.com/hidizs-x-linsoul-ap80-pro-max-review/
- Notebookcheck launch: https://www.notebookcheck.com/AP80-Pro-Max-startet-als-relativ-guenstiger-Audio-Player-mit-vielen-Anschlussmoeglichkeiten-und-fuer-Anspruchsvolle.1136515.0.html
- Kicktraq: https://www.kicktraq.com/projects/hidizs/ap80-pro-max-all-in-one-hi-res-streaming-music-player/
- BCN Retail (Japan retail date): https://www.bcnretail.com/news/detail/20260405_615397.html
- Head-Fi AP80 family thread (search snippets only): https://www.head-fi.org/threads/ap80-hidizs-next-portable-hi-res-music-player.878141/
- HiBy mass storage guide: https://guide.hiby.com/en/docs/guides/usb/massstorage
- HiBy X1600 FAQ: https://guide.hiby.com/en/docs/question/audio_player/x1600_r
- Related notes: [HIDIZS_AP80_PRO_X.md](HIDIZS_AP80_PRO_X.md), [HIBY_R1.md](HIBY_R1.md)

Not read: Headfonics and Audiophile Heaven (403), Linsoul and the Hidizs
product page (429).
