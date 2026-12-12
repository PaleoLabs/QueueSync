# Sony NW-ZX300 / NW-A30 series (A35/A36/A37): research notes

Checked 2026-12-05. For "Sony NW-ZX300 and NW-A30 series players" (#76). Every fact is 🔶 (docs and
forums, no device check). Both run the same non-Android platform as the
A45/A55 in `SONY_WALKMAN.md`; this note lists only what differs. Where a
topic isn't mentioned here: same as SONY_WALKMAN.md. Defined on
2026-12-11 in `sony.walkman` with the A45/A55/WM1 (see "Re-check,
2026-12-11" at the end of SONY_WALKMAN.md, which covers both notes).

## Strongest sources

- Help Guides (English):
  NW-ZX300/ZX300A: https://helpguide.sony.net/dmp/nwzx300/v1/en/index.html
  NW-A35/A35HN/A36HN/A37HN: https://helpguide.sony.net/dmp/nwa30/v1/en/index.html
- Sony overseas firmware page, A35 1.20:
  https://www.sony.jp/products/overseas/contents/support/info/info_nw-a35_firmware_20170322.html
- Sony support microSD article (via search summary; sony.ca 403):
  https://www.sony.ca/en/electronics/support/articles/00200481
- Sony ZX300 2.02 download page (via search summary; 403):
  https://www.sony.ca/en/electronics/support/digital-music-players-nw-nwz-zx-series/nw-zx300/downloads/00016328
- Head-Fi threads: https://www.head-fi.org/threads/sony-nw-zx300.854693/ ,
  https://www.head-fi.org/threads/sony-nw-a30-series.815843/

## Popularity (bar from #72)

#72's bar is written for third-party firmware; applied here loosely
(used market, community, firmware support).

- **NW-ZX300: passes.** Used units listed on eBay at about US$220-310 in
  2025 (asking prices, several sellers; search summary). Head-Fi thread
  ~12,981 posts (post-count header, Dec 2020). Walkman One supports it
  (SONY_WALKMAN.md). Stock firmware frozen at 2.02 (2019): no support,
  but the A45 note accepted the same.
- **NW-A30 series: borderline pass.** Used A35 about US$131-138 on eBay
  (search summary); Head-Fi thread ~2,453 posts (Nov 2020 header), a
  fifth of the ZX300's. Walkman One supports it. Firmware frozen at 1.20
  (2017/2018), older than the A45's.

## Hardware

| | NW-ZX300 / ZX300A | NW-A35 / A36HN / A37HN |
|---|---|---|
| OS | same as SONY_WALKMAN.md | same |
| Built-in memory | ZX300 64 GB (~55.9 GB usable), ZX300A 16 GB (~12.3 GB) (Guide specs) | A35/A35HN 16 GB, A36HN 32 GB, A37HN 64 GB (Guide specs) |
| Card | microSD/SDHC/SDXC (Guide); 1 TB max per Sony article, ZX300 listed in only one regional copy | same; A3x series listed, 1 TB max |
| Track limit | 20,000 internal + card (Guide) | not stated in the Guide |
| Latest stock firmware | 2.02, 2019-08-29 (Windows and Mac; Sony support via search) | 1.20: Windows 2017-03-22 (Sony page), Mac 2018-03-15 (Sony AU via search). Fixes Thai text only |
| M3U since | in the v1 Guide, no version given | in the v1 Guide, no version given |
| USB | Hi-Speed USB 2.0 (Guide) | same |

ZX300 2.00 added manual album cover images, Digital Peak Meter, and
playlist rename (Sony download page via search; 2.00 date not found).
No A30 2.x firmware exists in any source found.

## Differences from the A45/A55

- **USB product IDs:** vendor `054c`. No storage-mode or DAC product ID
  found for either; not in Linux `quirks.c` (only the A45 DAC is).
  A StereoNET user says the A35 has no USB-DAC mode (search summary).
- **Drive names:** the Windows mass-storage page names the folders
  **WALKMAN** and **SD_CARD** (ZX300 and A30 Guides); Mac Finder pages
  say "[WALKMAN]" and a drive named after the card. So the card label
  may default to `SD_CARD`; the A45 note had no name. Unchecked on Mac.
- **USB mode:** both Guides say connecting enters USB Mass Storage mode
  by default; the menu switch is the same as the A50 Guide's.
- **Formats:** ZX300 matches the A55 list (incl. APE, MQA; to 384 kHz).
  A30 Guide lists no APE and no MQA; FLAC/WAV/ALAC/AIFF to 192 kHz; DSD
  to 11.2 MHz (converted to PCM). QueueSync's set (MP3, AAC, ALAC, WAV,
  AIFF) fine on both. Files ≥ 4 GB don't play.
- **Folders:** ZX300 lists only `MUSIC` (like WM1; no `LEARNING`). A30
  has `MUSIC` and `LEARNING` (language study), like the A45. Both: 8
  folder levels, don't rename root folders.
- **Playlists:** same rules as the A45 (M3U, 999 tracks, one drive per
  playlist). A30 Guide names Media Go (not Music Center) as the source
  app. The A30 playlist page doesn't mention renaming; the ZX300 one does.
- **Covers:** ZX300 Finder page has the A50 rule (image named after the
  album folder, baseline JPEG / non-interlaced PNG, ≤ 4096²). A Head-Fi
  user says it only applies to files with no embedded art (search
  summary). A30 Guide has no cover topic, and no source shows an
  A30 update adding one. Forum reports on A35 `folder.jpg`/`cover.jpg` conflict.

## Open questions for a device check

1. Storage-mode USB product ID for ZX300, ZX300A, A35/A36HN/A37HN.
2. Card drive name on a Mac after on-device format: `SD_CARD`? FAT32 or
   exFAT?
3. A30: does embedded art show; is `folder.jpg`/`cover.jpg` read?
4. ZX300: folder-named image vs embedded art, which wins?
5. Same M3U questions as SONY_WALKMAN.md (location, `.m3u8`, UTF-8) on
   firmware 1.20 (A30) and 2.02 (ZX300).
6. Does A30 1.20 read cards over 256 GB (1 TB claim is a generic article)?

## Not read

Sony support pages on sony.ca / sony.co.in / sony.com.au (HTTP 403;
facts from search summaries, noted); sony.jp update pages (timed out or
garbled); Head-Fi threads (only post-count headers via search); ZX300
2.00 release notes; A30/ZX300 microSD notes and format pages; ZX300 PDF
guide (binary, not parsed).
