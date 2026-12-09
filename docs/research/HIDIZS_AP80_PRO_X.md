# Hidizs AP80 Pro-X (stock firmware): research notes

Checked 2026-12-05. For "Hidizs AP80 Pro-X player" (#74). No one on the project has
one, so every fact here is 🔶 until a device check. Not Android: runs
HiBy OS 3.0 (Linux) on an Ingenic X1000, like the HiBy R2 II and R3 II
(2023) (see [HIBY_R2_R3_II.md](HIBY_R2_R3_II.md)). Shows up as USB storage
in "Storage" mode. No definition yet: this note is the research only.

**Siblings.** The AP80 and AP80 Pro are the same platform (X1000, HiBy OS
3.0; Hidizs spec pages). The **AP80 Pro Max** (2025) is not: it moved to
the Ingenic **X1600E** with Wi-Fi and AirPlay (Linsoul, Moonstar,
Headfonics), the HiBy R1 / R3 Pro II platform. It would start from the R1
note, not this one.

## Manual read (2026-12-09)

Hidizs's **AP80 PRO-X user manual** (26-page PDF, Chinese, English,
Japanese; Google Drive link on the download center,
https://drive.google.com/file/d/1UcRGVYG-Kb9gdayAgSyUtoyJoLT5sYtk):

- **USB:** "System settings > USB mode > Storage", then connect and copy
  to the card; "safely eject" before unplugging. *Audio* is the USB DAC
  mode.
- **Card:** "stores tracks in the external Micro SD, which supports up to
  512G". No built-in music memory.
- **Library:** scan needed on first use or a new card: "Player > Update
  database", or *System settings > Music database update mode*
  (Manual is one choice; the others aren't named). The Player menu also
  holds "Update database".
- **Firmware:** `update.upt` in the card root, card FAT32, then *System
  settings > Firmware update*; battery at least 30%.
- **Not in the manual:** a format list (the spec page gives only DSD and
  PCM rates), playlist files, covers, audiobooks, the version screen.
  Those stay as below: formats from HiFi Oasis and Kakaku, playlists from
  Hidizs's blog.

## Strongest sources

- Hidizs spec page: https://hidizs.net/pages/ap80pro-x-specifications
- Hidizs download center (firmware, all AP80 models):
  https://www.hidizs.net/pages/download-center
- Hidizs blog review (playlists), HidizsTeam, 2022-11-30:
  https://www.hidizs.net/blogs/ap80-pro-x-review/hidizs-ap80-pro-x-red-copper-dap-review
- HiFi Oasis database (formats, M3U, firmware; checked by them
  2026-11-30): https://www.hifioasis.com/dap/hidizs-ap80-pro-x/
- SoundPhile review (USB modes, card), 2023-08-14:
  https://www.soundphilereview.com/reviews/hidizs-ap80-pro-x-review-42258/
- Kakaku (formats, Japan release date):
  https://kakaku.com/item/J0000042939/spec/
- Head-Fi AP80 owner thread (300+ pages):
  https://www.head-fi.org/threads/ap80-hidizs-next-portable-hi-res-music-player.878141/
  (blocked by a security check; read only through search snippets)
- HiBy mass storage guide (file systems, generic):
  https://guide.hiby.com/en/docs/guides/usb/massstorage

## Popularity

Passes, judged as a player (the #72 bar is written for firmware, so this
borrows its spirit: still sold, widely reviewed, owners talking).
- Still sold: hidizs.net lists an "AP80 PRO-X + DH80S" bundle; a UK shop
  lists £189; Kakaku shows 5 Japanese shops (search results, 2026-12-05).
  Hidizs's own Pro-X product page returned 404, so "still sold by Hidizs
  alone" is not confirmed. The Pro Max (on sale 2026-03, BCN Retail) is its
  successor.
- Widely reviewed: Headphonesty (2022-09), Headfonia, Headfonics,
  SoundPhile, Hidizs's blog, Head-Fi showcase.
- Owner community: one long Head-Fi thread for the whole AP80 family
  (search shows pages past 300).

## Hardware

| | AP80 Pro-X |
|---|---|
| Chip / OS | Ingenic X1000, HiBy OS 3.0 (Hidizs spec). Linux version not given; HiBy's own X1000E players run Linux 3.10.14 |
| Built-in memory | none for music (HiFi Oasis "Internal storage: No") |
| Card | one microSD, up to 512 GB (Hidizs spec); a reviewer used 512 GB fine (SoundPhile) |
| Released | reviews from 2022-09 (Headphonesty); Japan 2023-01-18 (Kakaku) |
| Latest stock firmware | 1.1, no date, no notes (download center; HiFi Oasis agrees) |
| M3U | yes, M3U only (HiFi Oasis; Hidizs blog) |

Firmware updates: `update.upt` in the card root, card FAT32, then
*System setting › Firmware Update* (download center). AP80 Pro is at V1.6,
AP80 at V2.3, Pro Max at V1.2 (same page).

## Connecting

- *System settings › USB mode*: audio, **storage** or dock (SoundPhile).
  The AP80 Pro manual (French, via search) says the same: "Mode USB" -
  "Stockage". Connect steps should say "USB mode: Storage".
- USB mass storage. No source mentions MTP.
- **USB vendor:product ID: not found.** Probably HiBy's `0x32BB` like the
  R1 and R3 Pro II, but nothing says so. Chosen by hand until checked.
- Drive name: whatever the card's volume label is, as far as anyone says.
- File system: not stated by Hidizs for music; FAT32 needed only for
  updates. HiBy's generic guide says FAT, exFAT, NTFS (macOS: FAT/exFAT).
  Old AP80 owners report exFAT trouble and a 256 GB card dropping during
  USB transfer (Head-Fi snippets); some prefer a card reader.

## Music

- Formats (HiFi Oasis): MP3, WAV, APE, FLAC, DSF, DFF, CUE, WMA, OGG,
  AAC, ALAC, AIFF; Kakaku agrees for MP3, AAC, ALAC, WAV, AIFF. So all
  five formats Apple's apps give. Gapless: yes (HiFi Oasis).
- Library: sort by storage, albums, artists, genres, format (Headfonics,
  via search). An owner tips list says the database holds up to 20,000
  tracks; one owner had the scan freeze on a big card (Head-Fi snippets).
  How a rescan is started (auto or manual) is not found for this model.
- Folder browsing and a "play through folders" option (SoundPhile).
- File order inside a folder: unknown.

## Covers

- Shows album art on Now Playing and lock screen (Headfonia, SoundPhile).
- An owner says `cover.jpg` in the album folder works, and to shrink art
  that won't show (Head-Fi snippets, older AP80). Size limit unknown.

## Playlists

- `.m3u` yes, **`.m3u8` no** (Hidizs blog: "does not support M3U8").
- Location: `playlist_data` at the card root. Make one playlist on the
  player first so it creates the folder; a folder made on a computer
  didn't work for one owner (Hidizs blog; Head-Fi snippets).
- Paths: one owner says use `a:\` paths (Head-Fi snippet, older AP80).
  This matches HiBy's X1600E FAQ (`a:` = card). Relative paths from
  `playlist_data`: unknown.
- `.m3u` files can also be opened from the file browser (Hidizs blog).
- Same HiBy idea as the R2 II and R3 II (2023), and the same open
  questions there. Verdict: playlists **likely on**, M3U only, `a:\`
  absolute paths, until a check.

## Audiobooks and podcasts

- No audiobook or podcast mode, resume per file or `.m4b` found. An
  e-book reader exists (AP80 Pro V1.3 added it). Both **off**.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders.

## Third-party firmware

- No Rockbox port for the AP80, AP80 Pro or Pro-X (ROCKBOX.md has none;
  Head-Fi talk from a Rockbox X1000 porter: "maybe one day"). A HiFi Oasis
  list marks an AP80 Pro Max port "in development"
  (https://www.hifioasis.com/?p=16366, not opened). Nothing meets #72.

## Open questions for a device check

1. USB vendor:product ID and product string in Storage mode.
2. Does stock read exFAT cards formatted by macOS? Cards over 32 GB?
3. M3U: `a:\` absolute vs paths relative to `playlist_data`; forward
   slashes; CRLF/LF; UTF-8 with or without BOM; loaded automatically?
4. Library rescan: automatic on unplug, or manual only?
5. Track order in a folder: file name or tag?
6. Do `._*` files show as songs? Which folders does the player create?
7. Cover size limit; `folder.jpg`/`front.jpg` read?

## Not read

Head-Fi thread and showcase pages (security check); Headphonesty,
Headfonics, Headfonia and manuals.plus (403); hifigo and the hidizs.net
bundle page (429); Hidizs Pro-X product page (404); the AP80 Pro French
PDF (404); any Pro-X user manual; firmware 1.1 notes (none given).
