# Luxury & Precision P6 Pro (stock firmware): research notes

Checked 2026-12-05 for Lotoo PAW players (#42), which also names the
L&P P6 Pro. No one on the project has one, so every fact here is 🔶
until a device check. Not Android: L&P's own small system on a
button/touch R2R player that shows up as a USB drive. No definition
yet: this note is the research only. Head-Fi, Headfonia and Headfonics
pages refused the fetcher (bot check / 403), so most facts come from
search summaries of them and from the Sonus Apparatus forum.

## Strongest sources

- Phile-web launch news (Japan, 2020-12-09; specs for P6 and P6 Pro):
  https://www.phileweb.com/sp/news/d-av/202012/09/51717.html
- twister6 P6 review, page 2 (the P6's system; the Pro's UI is "quite
  similar" per Headfonia): https://twister6.com/2020/11/20/luxury-precision-lp-p6/2/
- Sonus Apparatus owners' thread (2022–2024), pages 6, 8, 9, 10:
  https://forum.sonusapparatus.com/t/luxury-precision-p6-p6-pro/79
- MusicTeck (US dealer) firmware page:
  https://shop.musicteck.com/pages/lp-firmware-upgrade
- Head-Fi thread "Interesting machine from Luxury n Precision" (not
  opened; search snippets only):
  https://www.head-fi.org/threads/interesting-machine-from-luxury-n-precision.918288/
- Headfonia P6 Pro review (not opened):
  https://www.headfonia.com/luxury-precision-lp-p6-pro-review/2/

## Popularity

Niche. Launched December 2020 at about $3,899 (Headfonia, via search)
/ ¥430,000 (Phile-web). One shared Head-Fi thread for all L&P players
(about 295 pages), a 10-page Sonus Apparatus thread, a 99-unit Ti99
edition (2023) and a 10th-anniversary edition (2025 posts). No Reddit
threads found. Owners call the UI weak ("the UI sucks", Sonus post 184,
2024-01-05). Below the bar people would expect for a built-in player;
fits a custom player better unless #42 wants it anyway.

## Hardware

| | P6 Pro |
|---|---|
| Chip / OS | Not named. P6: "Unix based minimalistic … operating system", boots in 3–4 s (twister6); "non-Android" (Head-Fi review via search) |
| Built-in memory | 64 GB "24bit ECC FLASH" (twister6 for P6; Phile-web: 64 GB for both) |
| Card | microSD; up to 1 TB on the Pro, 512 GB on the P6 (Phile-web). FAT32 only (see Connecting) |
| Latest stock firmware | **Unknown.** Owners name 1.0.0.3, 1.0.0.7, 1.0.0.8 (Sonus 2022-07-22; Head-Fi p. 215), 1.0.4 ("fixing … wrong indexing", Head-Fi), 1.0.0.5 for the 10th Anniversary. MusicTeck links Google Drive folders with no versions or dates |
| Firmware file | `LPFWPKG.ISO` copied to the root of internal storage, then reboot (Head-Fi post via search). Firmware differs per edition (P6, P6 Pro, Pro Ti, …); one owner bricked a P6 Pro with the wrong file |

## Connecting

- USB mass storage: "becomes visible like external storage drive"
  (twister6, P6); "Connecting it via USB only lets me transfer files"
  (Sonus, 2024-01-04). USB setting chooses data (MSC) or USB DAC
  (twister6; Head-Fi product page via search). No MTP mentioned.
- Drives: likely two (64 GB internal + card), but **drive names are not
  given anywhere.**
- **USB vendor:product ID: not found.**
- File system: FAT32. Cards over 32 GB must be FAT32 (Headfonics via
  search); exFAT cards are not read and the player offers to format
  them, which wipes the card (Sonus 2022-08-12; Head-Fi via search).
  4 GB file limit follows. Owners suggest formatting in the player
  ("Format Device", Advanced settings, twister6).
- Macs: one owner asked about Mac problems (Sonus 2023-10-25); no answer.

## Music

- Formats (Phile-web, both models): AAC, ALAC, FLAC, WAV, MP3, DFF, DSF,
  AIFF, SACD-ISO; twister6 adds APE, WMA. So MP3/AAC/WAV/ALAC/AIFF all
  listed. Extensions (.m4a?) not stated.
- Order: **follows the card's directory order, not names.** Owners say
  albums play "out of order" unless the card is sorted with DriveSort
  (Sonus p. 9, 2023-03-29); a reviewer found no sort-by-name option in
  folder play (Head-Fi via search). QueueSync would need to write files
  in play order.
- Library: "scan to Update media library" in the explorer (twister6);
  scans run when opening All Music or after USB unplug, can hang or
  crash, and are linked to long folder/file names (Sonus 2022-08-15,
  2023-04-11). Owners use "Browse by Directory" instead. Firmware 1.0.4
  is said to fix indexing.

## Covers

- Playback screen shows "a small thumbnail of embedded artwork"
  (twister6, P6). One forum post (search summary, post not opened) says
  L&P players use a folder image that must be named `cover`. Conflict:
  unresolved.

## Playlists

- On-device playlists: hold Enter to add a track (twister6); one track
  at a time, not whole folders (Head-Fi via search).
- **M3U/M3U8: owners say no import** (Head-Fi via search); nothing says
  later firmware added it. So: playlists off on stock.

## Audiobooks and podcasts

- Nothing found on resume, bookmarks, speed or chapters. Off.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders. Directory view
  shows the card's folders, so they may show. Unknown.

## Siblings (non-Android)

- P6 (2020): same system, buttons only, card to 512 GB (Phile-web).
- P6 Pro Ti99 and 10th Anniversary: P6 Pro variants, own firmware.
- W-series are USB dongles: skipped. L6/LP6 are older; not researched.

## Open questions for a device check

1. USB vendor:product ID; names of the internal and card drives.
2. Latest firmware version and date for the plain P6 Pro.
3. Does FAT32 formatted by macOS work, or only the player's format?
4. Folder play order: directory order only? Do tag track numbers count?
5. Covers: embedded, `cover.jpg`, or both? Size limits?
6. Do `._*` files show in Directory or break the scan?
7. Any M3U on the newest firmware? Any resume per file?
8. Which extensions: `.m4a` for AAC/ALAC, `.aif`/`.aiff`?

## Not read

Head-Fi thread and product pages (bot check), Headfonia and Headfonics
reviews (403), MusicTeck's upgrade PDF and Drive folders, the L&P site.
