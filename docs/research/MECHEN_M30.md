# Mechen M30 (stock firmware): research notes

Checked 2026-12-04 for "Mechen M30 player" (#38). No one on the project
has an M30, so every fact here is 🔶 until a device check. Not Android:
a button player with Mechen's own firmware that shows up as a USB drive.
No definition yet: this note is the research only.

## Strongest sources

- Mechen's own user guide with a 36-item FAQ, as copied on ManualsLib
  (22 pages, read page by page):
  https://www.manualslib.com/manual/3048748/Mechen-M30.html
- A shorter copy of the basic manual on ManualsLib:
  https://www.manualslib.com/manual/3101217/Mechen-M30.html
- HiFi Oasis database page: https://www.hifioasis.com/dap/mechen-m30-2/
- Mechen product page (JavaScript only; little text came through):
  https://www.mechen.com.cn/productinfo/863716.html

"Manual" below means the ManualsLib user guide unless noted.

## Hardware

| | M30 |
|---|---|
| Chip / OS | **SoC unknown**; no source names it. DAC/codec WM8965, amp TPA6530 (HiFi Oasis). Own firmware, not Android |
| Built-in memory | none: "There is no internal storage on this device, memory card only" (manual FAQ 15; HiFi Oasis "Internal storage: No") |
| Card | microSD, 64 GB card in the box (retail listings, Mechen page); up to 256 GB (HiFi Oasis, listings) |
| Track limit | the Music view shows at most 4,000 tracks; more play only from Folder view (manual p. 8, FAQ 16) |
| Latest stock firmware | **unknown**: no version numbers anywhere. One file, `MECHEN_M30.HEX`, from Mechen's site or a Google Drive link in the manual |
| M3U | no: "Doesn't support M3U playlist" (manual); HiFi Oasis "M3U Playlist Support: No" |

Sub-variants: older units have micro-USB ("It's the micro-usb", manual
FAQ 28; a Desertcart review says the same). Newegg listings first
available 2024-11-08 say USB-C. Nothing says whether the firmware
differs between the two. No other variants found.

Firmware update (manual): copy the `.HEX` file to the player, then
Settings › "Auto upgrade" › Yes, then hold POWER. Only one `.HEX` file
may be on the player or the update fails (search summary of a
manuals.plus copy, not read directly). Mechen hands out special firmware
by email (screen-locked volume, permanent sleep timer; FAQ 2, 26).

## Connecting

- USB mass storage: on a computer it appears "as a new disk", like a
  flash drive; files are dragged in (manual). No MTP mentioned.
- One drive only, the card (no built-in memory). **Drive name unknown**;
  presumably the card's volume label, but no source says.
- No USB mode prompt described; no USB DAC mode (HiFi Oasis). Not
  detected → try holding play/pause while plugging in (manual FAQ 36).
- **USB identity: unknown.** No source gives a vendor:product ID or SCSI
  strings. Chosen by hand until checked.
- **File system: unknown.** The manual names FATSorter for folder order
  (below), which implies a FAT-family card, but FAT32 vs exFAT isn't
  stated. Settings has "Format device"; what it writes is not said.
- Not iTunes-compatible (FAQ 11). OTG "not good" (FAQ 32).

## Music

- Formats: manual lists MP3, WMA, WAV, APE, FLAC, "ACC" (AAC), OGG,
  AIFF, DSD64; HiFi Oasis lists DSD, WAV, FLAC, APE, MP3, OGG, M4A, WMA;
  listings add DSD128 and CUE.
- **AAC plays in mono only** "for technical and configuration reasons"
  (manual FAQ 24). So AAC is off for QueueSync.
- **ALAC is not listed anywhere**; whether "M4A" covers it is unknown.
  AIFF is in the manual's list but not HiFi Oasis's. Safe set: MP3, WAV;
  FLAC also listed everywhere.
- No gapless (HiFi Oasis); a "track cut-off" issue is known and "can't
  be solved yet" (FAQ 6).
- Order inside a folder: by file name, "according to ASCII encoding
  rules" (Japanese kana, then digits, then letters); it "cannot access
  and sort by track number" (manual p. 4; ManualsLib 3101217). QueueSync's "01 Title"
  names sort right; tracks past 9 need the zero padding.
- **Folder order is the order folders were written to the card**, not
  alphabetical: "first saved folders rank the 1st" (manual p. 8). Mechen
  tells users to run FATSorter. So QueueSync should create folders in
  name order, or a re-sort is needed; adding a new album later puts it
  last.
- Views: Music (All songs, Artists, Albums, Genres, Last played), Folder
  view, My Favorite. Settings has "Update playlist", not explained
  anywhere; it may be the library refresh. **How the library updates
  after USB is unknown.**

## Covers

- Embedded in the tags only, shown as a small thumbnail; JPEG only (PNG
  "unsupported"), at most 640×640 (manual FAQ 5, 9). Mechen suggests
  checking with Kid3.
- Lyrics win over the cover when a file has both (shorter manual).
- `folder.jpg` / `cover.jpg`: not mentioned; assume not read.

## Playlists

- **No playlist files.** Three fixed on-device lists ("Playlist on the
  go [1]–[3]", shown under My Favorite), filled one song at a time from
  the player; they can't be deleted and no new ones made; no bulk add
  (manual p. 4, 8, and copies).
- Mechen's advice: use folders as playlists (manual).
- So: playlists off on stock.

## Audiobooks and podcasts

- Resume after power off: yes, "it does have the resume function"
  (FAQ 33, asked about audiobooks). Whether that is the place in the
  file or only the track is unclear; "resume the song" (FAQ list).
- No bookmarks: "designed for music" (FAQ 10). No speed control (FAQ 25,
  30). No fast-forward with the wheel (FAQ 20).
- No audiobook or podcast folder or mode. Off until a device check.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders. Folder view
  lists folders on the card, so `.queuesync` and `._*` may show; macOS
  `._*` files may also count as tracks. Unknown.

## Shared platform?

- No source names the SoC, so no link to any player in docs/research
  can be shown. Its `.HEX` firmware and "Auto upgrade" menu differ from
  the Rockchip players (Fosi DAP Neo, Snowsky Echo/Echo Mini use `.IMG`)
  and it isn't Android like the Innioasis Y1. Unknown, not "none".

## Third-party firmware

- None found. Not in Rockbox's target list as far as searches show.

## Open questions for a device check

1. USB vendor:product ID and SCSI strings; the drive name on a Mac.
2. FAT32 or exFAT; does a 64–256 GB card formatted exFAT by macOS work?
   What does "Format device" write?
3. Folder order: confirm it follows write order; does writing folders in
   name order fix it?
4. What "Update playlist" does; does the library refresh on unplug?
5. ALAC in `.m4a`, AIFF: play or skip? AAC really mono?
6. Do `._*` files show as tracks or break the scan? Does `.queuesync`?
7. Resume: place in the file, per file, or just the last track?
8. Micro-USB vs USB-C units: same firmware and same behaviour?

## Not read

manuals.plus copies (incl. the 2024 listing B0DMDRXLFN), notice-facile,
manuals.online, Newegg and Audiophile Heaven review (all 403); the
Reddit hands-on thread (mirror reset); Mechen's manuals and firmware
pages (JavaScript only); the `.HEX` file and FATSorter (downloads).
