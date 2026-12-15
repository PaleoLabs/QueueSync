# HiFi Walker H2 / Surfans F20 (stock firmware): research notes

Checked 2026-12-05 for "HiFi Walker H2 / Surfans F20: stock firmware"
(#54). No one on the project has one, so every fact here is 🔶 until a
device check. Not Android: an Ingenic X1000 player with HiFi Walker's /
Surfans' own firmware on Linux. Defined 2026-12-07 as the H2's `stock`
firmware, music only (see Definition). Rockbox on these players is in
[ROCKBOX_EROSQ.md](ROCKBOX_EROSQ.md) (both models covered, #29, #35).

## Strongest sources

- HiFi Walker transfer guide:
  https://hifiwalker.com/blogs/hifi-walker-h2/transfer-music-to-hifi-walker-h2
- HiFi Walker Rockbox guide (stock menus, FAT32, firmware version):
  https://hifiwalker.com/blogs/hifi-walker-h2/hifi-walker-h2-rockbox-guide
- HiFi Oasis F20 review (HiFi-Dawson; the page says published 2026-02-06,
  updated 2026-02-24): https://www.hifioasis.com/reviews/surfans-f20-review/
- HiFi Oasis F20 database page: https://www.hifioasis.com/dap/surfans-f20/
- Rockbox Utility's player list, `utils/rbutilqt/rbutil.ini`:
  https://github.com/Rockbox/rockbox
- H2 manual quotes, via search snippets only (page 403):
  https://manualzz.com/doc/76455555/hifi-walker-h2-hifi-digital-audio-player-user-manual

## Hardware

| | HiFi Walker H2 | Surfans F20 |
|---|---|---|
| Chip / OS | Ingenic X1000 hardware of the AIGO Eros Q (rbutil.ini: "identical build"); stock is Linux (Rockbox's hosted port runs on it, ROCKBOX_EROSQ.md). DAC ES9018K2M (HiFi Walker) | Ingenic X1000, 32 MB RAM, ES9018K2M (HiFi Oasis); "proprietary operating system" (review) |
| Built-in memory | none found; card only (ROCKBOX_EROSQ.md) | none ("Internal storage: No", HiFi Oasis) |
| Card | microSD "up to 256GB" (HiFi Walker FAQ on its review page) | microSD up to 512 GB; older units 256 GB (HiFi Oasis) |
| Latest stock firmware | **unknown**; HiFi Walker's Download Center needs the current version typed in, not read | **unknown**; surfans.net not read |
| Variants | Rockbox Utility names versions V1.1–V1.2, V1.3 (own bootloader), V1.4–V1.6, V1.7–V1.8, V1.9–V2.3 | V2.2–V2.7, V3.0–V3.3, V3.4–V3.5 (rbutil.ini); early units micro-USB, later USB-C (review) |

The version labels are what Rockbox Utility asks the user to pick; HiFi
Walker reads the firmware version at *System Settings › About the Player
› Version* (some firmware: *Device Information › Version Information*).
Whether the labels are firmware or board versions isn't stated.

**Same name, other players:** the H2 Touch, H2 Mini, H20 Pro and H20 Ultra
(HiFi Walker) and the F20 Pro / Pro+ (Surfans; the Pro is Android 12,
audioreviews.org 2026-06-16) are different hardware, not covered here.

## Connecting

- Set *System Setting › USB Mode › USB* first; "Do not choose DAC"
  (HiFi Walker guide). The F20 review describes the same DAC / USB
  storage switch in System Settings.
- USB mass storage: "Open the H2 drive when it appears in Finder"
  (guide). No MTP mentioned anywhere.
- Without a card in, the computer "may not see" the player as a drive
  (guide). One drive: the card.
- **Drive name unknown.** The guide says only "H2 drive".
- USB ID `c502:0023`, shared by every Eros Q type (rbutil.ini; Rockbox's
  hosted config gives the same pair for the stock system). **The stock
  manufacturer and product strings are unknown**; Rockbox names itself
  "Rockbox.org", so the stock firmware needs its own signature.
- File system: exFAT works on stock (issue #54, from HiFi Walker); firmware
  updates need a "FAT32-formatted TF card" (Rockbox guide). Format on the
  player: *System Settings › Reset › Format TF card*.
- Firmware update: `update.upt` in the card's root, then *System Settings ›
  Firmware Update* (HiFi Walker; manuals.plus F20 FAQ says the same).
- Large copies: copy "in smaller batches"; all at once may slow or freeze
  the transfer (guide).

## Music

- Formats, F20 (HiFi Oasis): MP3, AAC, M4A, ALAC, WAV, AIFF, FLAC, APE,
  WMA, OGG, DFF, DSD64/128, PCM to 32-bit/384 kHz. H2 (HiFi Walker FAQ):
  MP3, WAV, AAC, FLAC, WMA, DSD128; a HiFi Walker blog also lists ALAC.
  **AIFF on the H2 is not stated.** Same firmware family, so likely the
  same list, but no source says so.
- Gapless: "Yes" on the F20, but it "varies between the two model
  variants" (HiFi Oasis); which variants is not said.
- Order (F20 review): Artists sorted A–Z, no "The"/"A" skipping; an
  artist's songs listed A–Z by title, not by album; disc number ignored,
  multi-disc albums merged. Artist tag only, no Album Artist. **Track
  order inside an album or folder is not stated.**
- Library: *Settings › Music Scan*, Automatic or Manual; ~10,600 tracks
  took about 4.5 minutes; "seems to only support up to 15,000 tracks"
  (F20 review; HiFi Oasis database also says 15,000). HiFi Walker: wait
  for the library to update after a transfer; if songs are missing,
  reinsert the card.

## Covers

- F20: art on Now Playing "if it is embedded in the file", can be turned
  off (review). **Whether stock reads `folder.jpg`/`cover.jpg`, and any
  size limit, are unknown.**
- H2: conflicting. A manualzz Q&A says no album art; a retailer listing
  says embedded art shows. Nothing from HiFi Walker settles it.

## Playlists

- `.m3u` and `.m3u8` (guide; H2 manual: "*.m3u or *.m3u8 format only").
- Only in the card's root; open from *Category › TF Card* (guide) or
  *Explorer*. The H2 manual says the Playlist menu doesn't show them: "Your
  *.m3u playlist files will be displayed from [Explorer]".
- F20: not imported into Category; playable from Explorer "if they use
  relative paths" (review). HiFi Oasis database: "M3U Playlist Support:
  No", meaning no library import.
- **Unknown:** whether a root-relative entry (`Music/…`) works (no
  source shows an example), slash direction, byte-order mark, line
  endings, entry limit. On-device playlists can't be exported (review).
- So: playlists possible, flat in the card's root, relative paths.

## Audiobooks and podcasts

- F20: resumes song and position at power-on, "only if you don't change
  tracks"; no bookmarks for audiobooks or podcasts (review). Nothing found
  for the H2. Off on stock.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders. Explorer lists
  card files, so `._*` and `.queuesync` may show. Unknown.

## Eros Q, Eros K, AGPTek H3

Rockbox treats all five as one player (rbutil.ini). Nothing found on
whether their stock firmwares match HiFi Walker's and Surfans' in
playlists or covers.

## H2 maker's manual (read 2026-12-07)

HiFi Walker's own H2 user manual, the PDF linked from its AliExpress
listing (https://ae01.alicdn.com/kf/Sbbe60451b4264accac4d965032d67226d.pdf,
15 pages, file dated 2025-08-04; no firmware version printed). It
settles several questions above, for the H2 only:

- **Covers: one JPG per song, named like the song.** *Settings › Album
  Cover* turns cover display on. The cover must be JPG and its "file name
  must match the corresponding music file name exactly", e.g.
  `testsong111.mp3` with `testsong111.jpg`. `cover.jpg`, `folder.jpg` and
  embedded art aren't mentioned. Lyrics follow the same rule (`.lrc`, on by
  default). So stock needs a cover style QueueSync doesn't have: a
  same-name picture beside each song.
- **Playlists:** `.m3u` and `.m3u8`, made on a computer; they "appear
  under [Explorer]", the card's file browser, not under Category ›
  Playlists (those are made on the player). The manual doesn't say they
  must be in the card's root; HiFi Walker's transfer guide does. Path
  style still unknown.
- **Formats** (spec table): DSF, DFF, WAV, APE, FLAC, WMA, MP3, OGG,
  AIFF, AAC. **Apple Lossless isn't listed.**
- **Library:** *Settings › Music Scan*: Automatic (when a card is
  inserted) or Manual (Menu button). Album, Artist and Genre need ID3 tags.
- **Limits:** 15,000 songs, and at most 1,600 songs per folder.
- **Resume:** *Memory Play* › Last Position resumes the last song where it
  stopped, for the whole player; the FAQ suggests it for audiobooks. No
  place kept per book, so audiobooks stay off.
- **USB:** *System Settings › USB Mode › USB*; the DAC option "will be
  discontinued". exFAT works, but firmware updates need FAT32
  (`update.upt` in the card's root).
- Gapless is a setting, off by default.

## Definition (2026-12-07, #54)

The `stock` firmware of `hifiwalker.h2`, listed first (what the player
ships with). The maintainer's decision: **covers and playlists off.** Stock shows
a cover only from a JPG named like each song, a style no other player
needs; building it for one player isn't worth it for now (project rule:
a drastic change that only one player needs is discussed first, and the
feature stays off). Playlists are off too: only the card's root, and the
path style is unknown.

- **Moved:** the H2's `playlists` and `albumCovers` went from
  `baseFeatures` into the Rockbox firmware's `features`, since a firmware's
  `features` can add or replace a block but not remove one. Rockbox's
  values are unchanged.
- **`features.music`:** MP3, AAC, FLAC, WAV, AIFF (the H2 manual's spec
  table); ALAC isn't listed, so it's off (converted or skipped).
- **Audiobooks, podcasts:** off; Memory Play keeps only the last song's
  place, for the whole player. **Photos:** no viewer.
- **`instructions.libraryScan`:** Settings › Music Scan, Automatic or
  Manual (Menu button), from the manual.
- **`reservedRootNames`:** `update.upt`, the firmware update file.
- **Recognition:** none. The USB IDs are Rockbox's, and the stock
  manufacturer string is unknown, so the Rockbox signature (which needs
  "Rockbox.org") doesn't match and the user chooses the player by hand.
  The connect steps now cover both firmwares (USB Mode › USB on stock).
- **`storage.fileSystems`** stays FAT only: player-level, and Rockbox
  needs it; stock firmware updates need FAT32 too.
- **No `versionLocation` or `firmwareSource`:** not documented.

## Open questions for a device check

1. USB manufacturer/product strings and drive name in USB mode.
2. Playlist paths: relative to the root? `/` or `\`? BOM, CRLF, limits?
3. Do playlists in a folder (not the root) show at all?
4. Covers: `folder.jpg`/`cover.jpg` read? Size limit? H2 at all?
5. Track order within a folder: file name or track tag?
6. AIFF and ALAC (in `.m4a`) on the H2; which F20 variants are gapless?
7. Do `._*` files show in Explorer or break the scan?
8. Exact latest firmware for each model, and whether H2 and F20 stock
   differ beyond branding.
9. Reserved folders and file name length limits.

## Not read

H2 manual on manuals.plus, manualzz and manualedistruzioni (403; PDF
not decoded); H2 FAQ list on manuals.plus (403); Head-Fi (bot check);
rockbox.org wiki (bot check); TechRadar review (no body); Yahoo copy
(403); surfans.net and HiFi Walker's Download Center (not reached).

## Audiobooks and podcasts on stock (re-check 2026-12-14, #183)

The rule changed: audiobooks or podcasts are on when the maker mentions
them, even if the player keeps no place.

- **H2 manual, FAQ Q15 (PDF p. 13):** "Yes, you can play audiobooks by
  downloading compatible audio file formats," and it suggests Memory Play
  › Last Position, one place for the whole player.
- **Surfans F20 manual, FAQ Q6 (PDF p. 10):** "audible books" here means
  audio books in general (no Audible or DRM wording).
- **HiFi Walker's blog (2026-04-27):** calls the H2 an audiobook player; no
  speed control, Audible AAX files don't play.
- **Held off:** QueueSync copies Apple Books' files as they are, usually
  `.m4b`, and HiFi Walker's format list (MP3, AAC, FLAC, WAV, AIFF)
  doesn't include `.m4b`. Whether the H2 reads that file name is unknown,
  so audiobooks stay Rockbox-only until that's settled.
- **Podcasts:** no mention from HiFi Walker or Surfans. Stay off.
