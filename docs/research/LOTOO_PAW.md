# Lotoo PAW players (stock firmware): research notes

Checked 2026-12-05 for "Lotoo PAW players" (#42), which names the PAW
Pico, PAW 5000 and PAW 6000. No one on the project has one, so every fact
here is 🔶 until a device check. None of them is Android: Lotoo runs its
own system (called LTOS / LotooOS by reviewers).

## Re-check 2026-12-14 and definitions

Re-checked against the ManualsLib manuals and Phile Web. Confirmed: PAW
6000 manual p. 3 "The player has no internal storage", up to 2 TB; p. 4
"Choose 'Storage' icon on the screen". Pico manual p. 7: a disk named
"PAWPICO", format exFAT (32 KB clusters; Master Boot Record on a Mac),
formatting not recommended unless needed; p. 16: formats include AIF,
ALAC and CUE, built-in flash only. GT2 manual p. 13 (Storage = external
USB disk), p. 24 (update the database after changing music), p. 43
(WAV / MP3 / FLAC / APE / OGG / M4A / AAC, DSD). Phile Web 2019: the M3U
fix covers only the PAW 5000, 5000 MKII and PAW Gold 2. Still not
found: USB IDs, M3U for the 6000 (snippet only), `cover.jpg`, art size.
The firmware dates from mp3tidalwave are repost dates; the download paths
suggest 2020 builds.

Definitions built: `lotoo.paw-6000`, `lotoo.paw-gt2` (Gold Touch,
Titanium, Mjolnir as aliases; see `LOTOO_PAW_GOLD_TOUCH.md`) and
`lotoo.paw-pico`. Music MP3, AAC, FLAC, WAV on the touch players, every
format on the Pico; covers inside at 500 px (no Lotoo limit; a guess);
playlists, audiobooks, podcasts, photos off; `UPGRADE` (and the Pico's
`pawpico.coe`) reserved. The **PAW 5000 MKII is not defined**: no source
shows it mounting as a USB drive.

## Strongest sources

- PAW 6000 user manual (ManualsLib preview):
  https://www.manualslib.com/manual/2223092/Lotoo-Paw-6000.html
- PAW Pico manual: https://www.manualslib.com/manual/4317062/Lotoo-Paw-Pico.html
- PAW 5000 MKII quick manual:
  https://www.manualslib.com/manual/1547442/Lotoo-Paw-5000-Mkii.html
- Same-family touch manuals (same UI and OS as the 6000): PAW Gold Touch
  Titanium https://www.manualslib.com/manual/2334015/Lotoo-Paw-Gold-Touch-Titanium.html,
  PAW GT2 https://www.manualslib.com/manual/3788459/Lotoo-Paw-Gt2.html
- Firmware notes, Japanese distributor news via Phile Web:
  2018-06-20 https://www.phileweb.com/news/d-av/201806/20/44301.html,
  2019-08-02 https://www.phileweb.com/news/d-av/201908/02/48104.html
- Firmware reposts on mp3tidalwave UR (blog, dated):
  https://mp3tidalwave-ur.blog.jp/archives/52912849.html (2024-06-19),
  https://mp3tidalwave-ur.blog.jp/archives/52916731.html (2024-10-25),
  https://mp3tidalwave-ur.blog.jp/archives/52931023.html (2025-08-26)
- Twister6 PAW 6000 review (2020-04-12):
  https://twister6.com/2020/04/12/lotoo-paw-6000/2/

Lotoo's own site (lotoo.cn, download.lotoo.cn) refused connections, and
Head-Fi served a bot check, so nothing here is from Lotoo's site directly.

## Hardware

| | PAW Pico | PAW 5000 MKII | PAW 6000 |
|---|---|---|---|
| Chip / OS | ADI Blackfin 706 DSP; Lotoo firmware, OS not named (Pico manual) | Lotoo firmware, OS not named in the manual | Lotoo's own OS, shared with PAW Gold Touch (Phile Web 2019); "Unix OS" per the Twister6 reviewer in a comment |
| Screen | none: buttons, LED, phone app (Head-Fi showcase, via search) | small screen, buttons | touch screen |
| Built-in memory | 32 GB (FCC filing, via search); no card | none: "hasn't memory capacity", won't power on without a card (manual) | none (manual; Headfonia via search) |
| Card | none | microSD up to 2 TB, FAT32 or exFAT (manual) | microSD ("TF"); 2 TB in the FCC copy of the manual (via search) |
| Latest stock firmware found | 1.3.0.21, 2018-06-20 (Phile Web) | 7.3.0.18_JP, 2019-08-02 (Phile Web) | 1.2.0.15, 2025-08-26 (mp3tidalwave) |
| M3U | unknown | yes, `.m3u` UTF-8 relative (7.3.0.18 notes) | some support, details thin (see Playlists) |

The original PAW 5000 (6.3.0.25, same 2019 M3U fix) is the older sibling
of the MKII. PAW 6000 firmware history (🔶): 1.2.0.5 (Jan 2020, user
playlists reorderable, database stability), 1.2.0.12 (2024-06-19, fixes
wrongly deleted user playlists, card compatibility), "1.2.1.13"
(2024-10-25, ID3 parsing, database stability; the number may be a typo
for 1.2.0.13), 1.2.0.15 (2025-08-26, "system stability"). A 2021 update
added ID3 tags in WAV for the 6000 and Gold Touch (Phile Web, via search).
Firmware file: `P6K-FullPackage-1-2-0-5.coe` style (chinagadgetsreviews).

## Connecting

- **PAW 6000 and touch family**: USB-C. On connect, choose the "Storage"
  icon on the screen (6000 manual via search); the GT2 manual lists
  Charging, Storage, USB DAC (computer), USB DAC (phone), and calls
  Storage "an external USB disk device". So USB mass storage, with a mode
  prompt. Connect steps must say "choose Storage". A Mjolnir review says
  the mode can't be changed until the cable is unplugged.
- **PAW Pico**: shows a removable disk named **"PAWPICO"** (manual p. 7).
  No mode prompt mentioned.
- **PAW 5000 MKII**: USB 3.0 Micro-B; the quick manual only mentions the
  cable for charging. The PAW 5000 is described as transferring files over
  USB (reviews via search), but **USB storage on the MKII is not confirmed
  by any source read.**
- **Drive names**: only "PAWPICO" is known. For card players, presumably
  the card's own label; no source says.
- **USB vendor:product ID: none found** for any model.
- **File system**: Pico manual says format it exFAT (32 KB clusters on
  Windows, Master Boot Record on a Mac). 5000 MKII: FAT32 or exFAT, and
  format a new card in the player first. 6000: not stated; the touch
  manuals only say a card in the wrong format must be formatted in the
  player.

## Music

- Formats: Pico lists DSD (DFF/DSF/ISO), FLAC, APE, WAV, MP3, WMA, OGG,
  M4A, AAC, WavPack, AIF, ALAC, CUE (manual). The GT2 and Titanium
  manuals list WAV, MP3, FLAC, APE, OGG, M4A, AAC and DSD; **ALAC and AIFF
  are not named for the 6000 family.** Unsupported files are hidden.
  QueueSync's safe set: MP3, AAC, WAV (all models).
- Gapless on the 6000: a setting, "tested to work perfectly" (Twister6).
- Order: touch family sorts lists "by quality and by name" from a filter
  button (Titanium manual p. 10). Order inside an album folder is unknown.
- Library: touch family keeps a media database. "After updating music
  files on the SD card, update the database", or removed files in
  playlists cause errors; "Reinsert the SD card for a database rescan"
  (Titanium manual pp. 13, 29). Whether it rescans after USB disconnect is
  unknown. Folders view browses the card directly (Twister6).
- Pico and 5000 MKII: nothing on a library scan.

## Covers

- 6000 family: shows the current song's cover; embedded art shows, with a
  default picture when none is embedded (Twister6; Titanium manual).
- `folder.jpg` / `cover.jpg`: **unknown** for all models.
- Size: one Head-Fi user (search snippet only) says 1400×1400 art looked
  grainy on the 6000; another says 1200×1200 is fine on the Gold Touch.
- Pico has no screen, so no covers. 5000 MKII: unknown.

## Playlists

- On-device: touch family has three built-in editable lists, "My
  favorite", "Recent", "All songs", plus user-made lists; deleting one
  doesn't delete files (6000 and Titanium manuals).
- M3U on 5000, 5000 MKII and PAW Gold: 2019 firmware improved "M3U
  playlist recognition: UTF-8 encoding, `.m3u` extension, relative paths"
  (Phile Web 2019). Read: `.m3u`, UTF-8, relative paths. M3U8 not named.
- M3U on the 6000: a firmware note says "Symbol '/' in m3u files is
  supported" (1.2.0.10, via search summary; source page not opened). A
  Head-Fi user (search snippet) says the `.m3u` can be in any folder, uses
  relative paths, is opened from Folders view, and does not appear in the
  Playlists list; their workaround was to add its songs to a player
  playlist. **Weak: no official statement on M3U for the 6000.**
- Pico: unknown.
- So: playlists possible on 5000 MKII (`.m3u`, UTF-8, relative, `/`);
  6000 off until a device check.

## Audiobooks and podcasts

- Resume after losing power added to 5000, 5000 MKII, Gold 2 in 2018
  (Phile Web). Nothing on per-file position, speed or chapters for any
  model. The 6000 manuals don't mention resume. Off on all.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders. The touch family
  shows only playable audio files in the file browser (manuals), which
  suggests `._*.mp3` could show as broken tracks. Unknown.

## Open questions for a device check

1. 6000: USB vendor:product ID in Storage mode; card drive name on a Mac.
2. 5000 MKII: does it mount as USB storage at all, and its ID?
3. 6000: does a `.m3u` / `.m3u8` with relative or `/`-rooted paths load,
   and where does it show?
4. Does the 6000 rescan after USB disconnect, or only on card reinsert?
5. ALAC (.m4a) and AIFF on the 6000.
6. `folder.jpg` read? Embedded art size limit?
7. Do `._*` files show as tracks or break the scan?
8. Track order inside an album folder: file name or tag?
9. Pico: is the app still available, and is anything beyond file copy
   needed?

## Also named in #42

- Luxury & Precision P6 Pro: non-Android, FAT32 only, "MSC mode" USB per
  spec sheets; a 2022 Head-Fi reply says no `.m3u` import (search
  snippets only, not read). Worth its own note. L&P W series are USB
  dongles, not players.
- Lotoo's current players are the touch family: PAW 6000, PAW Gold
  Touch / Titanium, PAW GT2, Mjolnir (2024, "non-Android", LTOS, SD up to
  2 TB, Storage or USB DAC mode on connect: The Headphone List review),
  and PAW Gold 10th Anniversary (2026-02-20, LotooOS, 800 units: Phile
  Web). All likely share the 6000's behaviour; unconfirmed.

## Not read

Lotoo's site, download pages and full manual PDFs (connection refused);
ManualMachine and fccid.io manual copies (403); Head-Fi threads (bot
check); Headfonia and Headfonics reviews (403); the TOPWING page (429);
the Korean sound-square firmware post (gone). Head-Fi facts above come
from search summaries only.
