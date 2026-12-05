# Fosi DAP Neo (stock firmware): research notes

Checked 2026-12-04 for "Fosi DAP Neo player" (#32). No one on the project
has a DAP Neo, so every fact here is 🔶 until a device check. Not Android:
a Rockchip microcontroller player that shows up as USB storage. No
definition yet: this note is the research only.

## Strongest sources

- Fosi support page (user manual PDF, FAQ, quick start, changelogs):
  https://support.fosiaudio.com/products/dapneo
- Fosi firmware page (V1.3.7 to V1.6.2):
  https://support.fosiaudio.com/products/dapneo/b1bc/e69e
- DAP Neo CE, a GPL patch project that took apart stock V1.3.7
  (`analysis/*.md`: usb_msc, storage_stack, library_m3u,
  platform_architecture, DP3_V137): https://github.com/cfong2001/Fosi_DAP_Neo_CE
- HiFi Oasis database page (checked 2026-11-30):
  https://www.hifioasis.com/dap/fosi-audio-dap-neo/
- HiFi Guides review (2026-11-14):
  https://forum.hifiguides.com/t/fosi-audio-dap-neo-pocket-appeal-frustrating-browsing/47430

The CE facts come from reading the firmware's code, not from using a
player: good for "the code has no M3U", weaker for "it behaves like X".

## Hardware

| | DAP Neo |
|---|---|
| Chip / OS | Rockchip RKNanoD family, dual Cortex-M3, custom firmware, no Linux (CE platform_architecture.md, "high-confidence inference"; kanofw README says RKnano) |
| Built-in memory | a small system drive, "DAP Sys", for firmware only; Fosi says not to put music on it. Size not stated. HiFi Oasis says "Internal storage: No" |
| Card | microSD, 16 or 64 GB card in the box; up to 256 GB, FAT32 (Fosi FAQ 4) |
| Track limit | 20,000 (V1.5.5, split over up to 3 media libraries; HiFi Oasis) |
| Latest stock firmware | V1.6.2, 2026-11-23 (Fosi firmware page) |
| M3U | no (CE library_m3u.md; HiFi Oasis "M3U Playlist Support: No") |

Firmware history (Fosi; dates from the download links, so 🔶):
V1.3.7 2026-10-23 (lock screen option, folder repeat fix), V1.5.5
2026-11-02 (media libraries 1–3, prompt to update the library when a card
goes in, manual "Update Media Library"), V1.6.1 2026-11-16 (gapless for
FLAC of the same sample rate, "optimized song file reading"), V1.6.2
2026-11-23 ("improved memory card compatibility"). Files are named
`DP3_V137.IMG`, `DP3_V155.IMG`; V1.6.x come as `DAP Neo FW_V16x.rar`.

## Connecting

- On connect the player shows a "USB Connection" menu: choose "USB Data
  Copy" for file transfer; "USB Audio DAC" is the other choice (Fosi
  manual summary on the support page). Connect steps must say so.
- USB mass storage, no driver needed on macOS (Fosi). CE found a standard
  mass storage class (SCSI, bulk-only) in stock code; no MTP anywhere.
- Two drives appear: "DAP Sys" (system, firmware updates go in its root)
  and the card. **The card's drive name isn't given**; it is whatever the
  card's volume label is, as far as anyone says.
- **USB identity unconfirmed.** CE's platform_architecture.md gives
  `071b:3203` for storage mode and `071a:3289` for USB DAC mode, but its
  usb_msc.md says the IDs "still need verification". SCSI inquiry string
  in the code: "Fosi Audio DSP Neo 1.00" (sic, "DSP"). Chosen by hand
  until checked.
- File system: FAT32 per Fosi (format on a computer). exFAT on stock is
  not mentioned; the CE analysis doesn't settle FAT variant either.
- Recovery: Rockusb, holding Vol+, Vol− and OK while plugging in (CE).

## Music

- Formats (Fosi): MP3, FLAC, WAV, M4A, APE, DSD. The stock code's
  extension list (CE) also has AAC, M4A, MP4, OGG, WMA, DFF, DSF.
  **ALAC and AIFF are not listed anywhere**; whether "M4A" covers ALAC
  is unknown. QueueSync's safe set: MP3, AAC, WAV.
- Gapless: none at launch; V1.6.1 adds it for FLAC only.
- Order: "All Songs" is "in title order" (Fosi). Stock sorts by plain
  character codes, so "Track 10" comes before "Track 2" (CE, from code,
  not tested). Zero-padded track numbers in file names keep folders in
  order. The HiFi Guides review says folder and track order were
  "inconsistent" on early firmware. Fosi offers a "DAP Neo Music Sorting
  Tool" (not opened): what it does is unknown.
- Library: a database on the internal memory, not a file on the card
  (CE). Rebuilt only by "Update Media Library" (Settings) or the prompt
  when a card goes in (V1.5.5); Fosi also says it updates after USB is
  disconnected. New files show in Folders before the library is rebuilt.
- Tags: garbled tags → save as UTF-8 and update the library (Fosi FAQ 6).
- Browse: Now Playing, All Songs, Playlists, Artists, Albums, Folders.

## Covers

- Album art shows by default (Fosi). Stock code parses ID3v2, APE, Vorbis
  and FLAC pictures (CE). **Size limits and whether stock reads
  `folder.jpg` are unknown.** Fosi has a web "Album Art Editor"
  (https://dapneo.fosiaudio.com/), not looked into.
- Lyrics: `.lrc` with the same name, same folder (Fosi).

## Playlists

- **Stock reads no playlist files.** CE searched the stock code for
  m3u, m3u8, #EXTM3U, pls, xspf: none. Stock has four fixed on-device
  lists, "Playlist A–D", plus "My Favorite", kept in the library
  database and filled from the playback screen (CE; Fosi: "Four
  playlists are available").
- So: playlists off on stock.

## Audiobooks and podcasts

- A "Breakpoint" resume setting (Song / Position / Off) in the stock UI
  (CE string table); Fosi's manual only says Now Playing resumes the
  last track. No per-book place, speed or chapters found. Off until a
  device check shows Position resume is per file.
- E-books: TXT (UTF-8/UTF-16), not relevant.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders on stock. Folders
  view lists the card's files, so `.queuesync` may show. Unknown.

## Third-party firmware (not part of #32)

- DAP Neo CE (4 stars, 149 commits): patches stock V1.3.7; adds M3U/M3U8
  (relative, card-root or `D:\` paths, ≤ 150 entries) and natural sort.
  Can't install over V1.5.5 or newer.
- kanofw (rizukikano/kanofw, 0 stars, 1.0-beta): M3U tab, cover.jpg.
- HydOS (https://www.jorge.io/hydos, 1.0.0, 2026-11-20): gapless,
  ALAC/AIFF, cover.jpg, exFAT. Installed as `RKNANOFW.IMG` on DAP Sys.
- "NeoPod" is named by the HiFi Guides review; no project page found.
- All three are new and small; none meets the popular-firmware bar (#72)
  yet.

## Open questions for a device check

1. USB vendor:product ID in "USB Data Copy" mode (`071b:3203`?), and the
   card drive's name on a Mac.
2. Does stock read exFAT, or cards over 32 GB formatted FAT32 by macOS?
3. Track order inside an album folder: file name or tag track number?
4. ALAC in .m4a, AIFF: play or skip?
5. Covers: embedded size limit, `folder.jpg`/`cover.jpg` read or not.
6. Do `._*` files show or break the library scan? Does `.queuesync` show?
7. Does Position resume keep a place per file (audiobooks)?
8. What the Music Sorting Tool does (hints at a sort problem).

## Not read

The user manual PDF, the Music Sorting Tool zip and the V1.6.x archives
(downloads); Fosi's product page (HTTP 429); Headfonics and Root Nation
reviews (403).
