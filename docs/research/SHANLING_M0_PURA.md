# Shanling M0 Pura (2026): research for its player definition

Researched 2026-12-05. For "Shanling M0 Pro and M1 Plus players" (#36).
Nobody on the project has one, so every fact here is unconfirmed until a
device check. Labels:

- **Shanling** — Shanling's own site, news posts or forum.
- **Users** — reviews, shop listings, forums.
- **Unknown** — nothing found; on the device checklist below.

Compared throughout with the M0 Pro, using
[SHANLING_M0PRO_M1PLUS.md](SHANLING_M0PRO_M1PLUS.md). Very little has been
written about the Pura's file handling yet; most "same as M0 Pro" lines are
an inference from the shared chip and OS, and say so.

## 1. The player in one paragraph

A tiny touchscreen player (1.54-inch, 240×240) running Shanling's
**MTouch OS** (Linux-based, not Android) on an **Ingenic X1000** with 32 MB
RAM (**Users:** AV Watch, HiFi Oasis database and review, Mobile
Audiophile). Two Cirrus Logic CS43131 DACs. **No internal storage**: one
microSD slot, up to 2 TB (**Shanling**/**Users**). Fourth generation of the
M0 line: M0 (2018), M0 Pro (2023), M0s (2024), M0 Pura (2026) (**Shanling**
calls it the fourth generation; dates from eCoustics). Announced early July
2026 (StereoNET 2026-07-09); Japan release 2026-07-24. **In production:
yes**, new in 2026. Price US$129 / €129 / £129 (**Shanling**); some shops
$139.99–149.99. Popularity: Shanling calls the M0 line a long-standing top
seller (**Shanling**); widely reviewed at launch (StereoNET, What Hi-Fi,
Darko, HiFi Oasis, Headfonics, Mobile Audiophile, Gear Patrol). No Head-Fi
thread for the Pura turned up in search; firmware chatter is thin so far.

**Compared with the M0 Pro (Users):** same X1000 chip (the M0 Pro's chip is
disputed in our M0 Pro note: X1000 or X2000; the Pura sources agree on
X1000), same MTouch OS, same body (cases fit both), same 5-pole 3.5 mm
balanced jack, same 2 TB microSD, same 20,000-track library limit. Changed:
DACs (M0 Pro: dual ES9219C), shorter rated battery (9.5 h vs 14.5 h), no
card-slot cover, new USB digital transport mode. **Firmware is NOT shared:**
Shanling warns M0 Pro firmware bricks an M0 Pura (**Shanling**, forum
topic 18).

## 2. Connecting to a Mac

- **USB modes (Users, AV Watch):** USB DAC (up to 32-bit/192 kHz, DSD128)
  and USB digital transport (feeds an external DAC). A storage mode is not
  named by any Pura source, but the Pura has no Wi-Fi and microSD only, so
  USB is the only way to load the card without a reader. **Inference:**
  likely the M0 Pro's System › USB Mode setting with USB Storage / USB DAC.
  **Unknown** until checked.
- Mass storage vs MTP: no source mentions MTP for any MTouch player. The
  M0 Pro is mass storage (USB 2.0). Pura: **Unknown**, likely the same.
- **USB IDs: Unknown.** No vendor:product ID, USB strings or SCSI
  vendor/product found. The M0 Pro note's best guess (Linux's generic
  gadget, `0525:a4a5`, "File-Stor Gadget", like the Q2) is the likely
  candidate here too, which would mean USB IDs can't tell a Pura from a Q2
  or M0 Pro.
- File system: Shanling ships/recommends exFAT on its cards (**Shanling**
  rep, M0 Pro thread). Pura-specific: **Unknown**. Partition layout and
  volume name: **Unknown** (presumably the card's own label).
- One drive (the card); no internal storage to show.
- macOS quirks: none reported for the Pura. Sibling reports (M0 Pro, M1s):
  card sometimes not seen in storage mode; old M0 slow (10–15 MB/s) and
  dropping the link. A card reader is the fallback.

## 3. Folder layout

- **Inference from the M0 Pro (Shanling notes for the M0 family):**
  playlists imported from `_explaylist_data` at the card root; firmware as
  `update.bin` in the card root. Not confirmed for the Pura.
- Library database location, hidden files, other reserved folders:
  **Unknown**.

## 4. Music

- **Formats.** Sources disagree on Apple formats:
  - AV Watch (Japanese launch spec): APE, FLAC, **ALAC**, WAV, AIFF, AIF,
    DTS, MP3, WMA, AAC, OGG, MP2, **M4A**, AC3, CUE, M3U.
  - Mobile Audiophile: DSD (ISO/DSF/DFF), FLAC, WAV, AIFF, **ALAC**, APE,
    MP3, AAC, OGG, WMA, **M4A**.
  - HiFi Oasis: MP3, WAV, APE, FLAC, DSF, DFF, ISO, CUE, WMA, OGG, AAC,
    **OPUS**, AIFF, **M4B** — no ALAC or M4A (same list as its M0 Pro page,
    so possibly copied).
  - So all five QueueSync formats (MP3, AAC/M4A, ALAC, AIFF, WAV) are
    listed by at least two sources. This is better evidence of ALAC than
    the M0 Pro had.
- Limits: PCM to 32-bit/384 kHz, DSD128 (**Shanling**). EQ works only on
  sources at 24-bit/48 kHz or lower (AV Watch).
- Tags: Artist and Album Artist used (HiFi Oasis review). ID3/MP4 tag
  versions, disc number, compilation, sort tags: **Unknown**.
- Browse: library by tags plus a file browser (HiFi Oasis).
- Library: **20,000-track limit** in the Music app, none in the file
  browser; a rescan is needed after changes (HiFi Oasis). Auto vs manual
  scan, speed: **Unknown** (M0 Pro: manual or automatic "Update Music").
- Gapless: yes (HiFi Oasis).
- Name/path limits, characters: **Unknown** (M0 Pro: leading/trailing
  spaces in names break the scan, Head-Fi excerpt).

## 5. Playlists

- M3U support: yes (HiFi Oasis database); M3U is also in AV Watch's
  format list.
- Folder, import method, path style: no Pura source. **Inference from the
  M0 Pro:** `.m3u` in `_explaylist_data` at the card root, imported from
  the Playlist screen, paths as `A:\Music\...`. **Unknown** for the Pura.
- `.m3u8`, encoding, line endings, `#EXTM3U`, re-import behaviour,
  player-made playlists: **Unknown**.

## 6. Album art

- Embedded art shows on screen (Mobile Audiophile). Folder images
  (`cover.jpg`/`folder.jpg`), size limits, progressive JPEG: **Unknown**.
  Use the Q2/M0 Pro baseline (1000 px baseline JPEG) until checked; the
  screen is only 240×240, so smaller would do.

## 7. Audiobooks

- M4B listed (HiFi Oasis), like M0 Pro V1.7. Chapters, per-book resume,
  speed, separate menu: **Unknown**; the M0 Pro has none of these. Off.

## 8. Podcasts

- No podcast mode found. **Unknown**; assume off.

## 9. Video

- No video (no source lists any; 240×240 music-only player). Off.

## 10. Photos

- No photo viewer mentioned. Off.

## 11. Other

- Lyrics: not stated for the Pura. The M0 Pro's V1.5 fixed long lyric
  lines (**Shanling**), so MTouch shows lyrics; `.lrc` vs embedded:
  **Unknown**.
- E-books, play counts, ratings written to the card: **Unknown** / none
  found.
- No Wi-Fi, no streaming (HiFi Oasis). Bluetooth 5.0 send and receive:
  sends LDAC/aptX/AAC/SBC, receives LDAC/AAC/SBC (**Shanling**/AV Watch).
  SyncLink remote control from the Eddict Player app (Mobile Audiophile).

## 12. Firmware

- Latest known: **1.1** (HiFi Oasis database, checked 2026-08-28). No
  changelog found. Shanling's forum firmware category (19 topics, checked
  2026-12-05) has **no M0 Pura topic**.
- Update: **Inference** from the M0 Pro: `update.bin` in the card root,
  then System Update. No Wi-Fi, so card-only. Never flash M0 Pro firmware
  (**Shanling**).
- Reading the version: **Unknown** (likely Settings › About).
- Custom firmware: none found.

## 13. What this means for QueueSync

- Music on; all five formats plausibly play (ALAC confirmed by two specs).
- Playlists on, by import, very likely the same scheme as the M0 Pro
  (`_explaylist_data`, `A:\` paths). If confirmed, the Pura, M0 Pro and
  probably M1 Plus can share one MTouch definition, differing only in
  names and maybe USB identity.
- Audiobooks, podcasts, video, photos off.
- Covers: embedded art; `cover.jpg` file unconfirmed; art size can be
  small (240 px screen).
- Recognition: USB IDs unknown and probably generic (Ingenic gadget), so
  recognition may need the card layout (`_explaylist_data`, `update.bin`)
  plus the user picking the model.
- Library cap 20,000 tracks: warn when a sync exceeds it.
- The USB connect step should say to set USB Mode to storage (not DAC).

## 14. Device checklist

1. Is there a USB Storage mode, and where (System › USB Mode)?
2. USB vendor:product ID, manufacturer/product/serial strings, SCSI disk
   vendor/product. Same as Q2/M0 Pro (`0525:a4a5`, "File-Stor Gadget")?
3. File systems accepted (exFAT, FAT32), partition layout, volume name.
4. Does ALAC in `.m4a` and AAC `.m4a` from Apple Music play?
5. Playlist folder and import steps; `A:\` vs `/mnt/mmc/` vs relative
   paths; `.m3u8`; UTF-8/BOM; CRLF; `#EXT` lines; re-import behaviour.
6. Folder cover files read? Size/progressive JPEG limits?
7. Library scan: automatic after USB disconnect or manual only? Track
   order inside an album: tag number or file name?
8. Do `._*` files show or break the scan?
9. m4b chapters/resume; lyrics (`.lrc` or embedded).
10. Firmware version location; folders the player creates on the card.

## 15. Sources

https://en.shanling.com/article-IntroM0Pura.html
https://forum.shanling.com/category/1/firmware-updates
https://forum.shanling.com/topic/18/m0-pro-firmware-update-v1.7
https://en.shanling.com/article-M0proV15.html
https://www.stereonet.com/news/shanling-m0-pura-shrinks-hi-res-playback
https://av.watch.impress.co.jp/docs/news/2125385.html
https://www.hifioasis.com/?p=13959
https://www.hifioasis.com/reviews/shanling-m0-pura-review-a-small-and-portable-dap-done-right/
https://mobileaudiophile.com/daps/shanling-m0-pura-review/
https://www.ecoustics.com/products/shanling-m0-pura/
https://www.linsoul.com/products/shanling-m0-pura
https://www.whathifi.com/us/hi-fi/portable-music-players/still-missing-your-old-ipod-nano-shanlings-small-affordable-portable-music-player-might-be-just-the-ticket
https://darko.audio/2026/07/shanlings-m0-pura-is-for-those-who-miss-the-ipod-nano/
https://www.head-fi.org/threads/shanling-m0-pro-ultra-portable-hi-fi-player-now-with-balanced-output.965329/page-17

**Maker's quick start guide (read 2026-12-07).** Shanling's M0 Pura quick
start guide (24 pages, Chinese, English and Japanese; no firmware version)
is the file Shanling's M0 Pro download page links as
https://en.shanling.com/catlog/M0Pro.pdf (found during the M0 Pro manual
pass). It answers checklist item 1 and part of §4, nothing about formats,
playlists or covers:

- USB: in **System**, set **USB Mode** to **USB Storage**; the card then
  shows on the computer. USB DAC is the other mode named; drivers are for
  Windows only.
- Library: after disconnecting, **System › Update Music › Update Music**
  loads the card's songs into My Music. Nothing about an automatic scan.
- microSD up to 2 TB; firmware file in the card's root, then System ›
  System Update.

Not read: Shanling's M0 Pura product and download pages (no specs in the
fetched page; download section HTTP 403), manuals.plus M0 Pura manual
(403), Headfonics and Darko reviews (403).
