# Shanling M0 Pro and M1 Plus (stock firmware): research notes

Checked 2026-12-04 for "Shanling M0 Pro and M1 Plus players" (#36). No one
on the project has either player, so every fact here is 🔶 until a device
check. Neither runs Android: both run Shanling's MTouch, a Linux-based
system on an Ingenic chip, like the Shanling Q2. The built-in definitions
(`shanling.m0-pro`, `shanling.m1-plus`) are made from this note.

## Strongest sources

- Shanling forum, firmware posts: M1 Plus V2.3 (2026-12-03),
  https://forum.shanling.com/topic/46/m1-plus-firmware-v2.3-update ;
  M0 Pro V1.7, https://forum.shanling.com/topic/18/m0-pro-firmware-update-v1.7
- Shanling download pages (firmware, manual, USB driver):
  https://en.shanling.com/download/118 (M1 Plus),
  https://en.shanling.com/download/95 (M0 Pro)
- Shanling firmware notes for the M0, M2X, M5s (the `_explaylist_data`
  import): https://en.shanling.com/article-FwUpdateDecember.html
- Shanling M1 Plus launch article: https://en.shanling.com/article/101246
- HiFi Oasis reviews by the same author, both with the M3U steps:
  M1 Plus (2025-09-11, updated 2026-05-11, firmware V2.1),
  https://www.hifioasis.com/reviews/shanling-m1-plus-review/ ;
  M0s and M0 Pro (2026-02-24),
  https://www.hifioasis.com/reviews/shanling-m0s-and-m0-pro-review/
- HiFi Oasis database pages (checked 2026-11-30):
  https://www.hifioasis.com/dap/shanling-m1-plus/ ,
  https://www.hifioasis.com/dap/shanling-m0-pro/

Head-Fi threads were behind a bot check; their facts below come from
search-result excerpts only, which is weaker.

## Hardware

| | M0 Pro | M1 Plus |
|---|---|---|
| Chip / OS | Ingenic, MTouch (Linux-based, HiFi Oasis review). **Which chip is disputed:** X2000 in Shanling's Head-Fi launch post and HiFi Oasis database; X1000 in the HiFi Oasis and Headfonics reviews | Ingenic X2000, MTouch (Shanling launch article); 128 MB RAM (HiFi Oasis) |
| Built-in memory | none (HiFi Oasis; manuals.plus listing) | none (HiFi Oasis) |
| Card | microSD up to 2 TB (manuals.plus listing, HiFi Oasis) | microSD up to 2 TB (HiFi Oasis; Head-Fi answer) |
| Track limit | 20,000 in the library, none in the file browser (HiFi Oasis) | was 20,000; **removed in V2.3** (Shanling) |
| Latest stock firmware | V1.7 (Shanling forum post 2026-07-03; the HiFi Oasis review puts the release in October 2025, so the forum date is likely a repost) | V2.3, 2026-12-03 (Shanling forum) |
| M3U | yes, by import (HiFi Oasis) | yes, by import (HiFi Oasis) |

Firmware notes (Shanling): M0 Pro V1.4 added OPUS and TAK; V1.5 fixed
playback of "certain files"; V1.6 improved 1.5 and 2 TB cards; V1.7 added
m4b. M1 Plus V1.8 added album art in folder browsing; V2.0 an on/off switch
for it; V2.1 new sort options and card formatting on the player; V2.3 no
track limit, "Added playlist sorting", USB DAC stutter fix. No V2.2 post
found. Updates: `update.bin` in the card's root, then System Update (M1
Plus also over Wi-Fi). M0 Pro firmware bricks an M0, M0s or M0 Pura.

## Connecting

- **USB mode is a setting, not a prompt:** System settings › USB Mode,
  with USB Storage, USB DAC and USB Audio (HiFi Oasis M0 Pro review). A
  Shanling rep on Head-Fi: the M0 Pro shows as storage "Just make sure
  USB Mode is set to USB Storage". **M1 Plus (Shanling's quick start
  guide):** swipe down for the quick menu, whose switch has USB Audio, USB
  Storage and USB DAC; set it to USB Storage. Connect steps should say to
  pick USB Storage first.
- USB mass storage (USB 2.0); no MTP mentioned anywhere. The M1 Plus also
  moves files over Wi-Fi (HiFi Oasis), not useful to QueueSync.
- **USB identity unknown.** No source gives a vendor:product ID. An M1s
  owner (Head-Fi excerpt) saw "Linux File-Stor Gadget USB Device" in
  Windows, the same disk name as the Q2 (`0525:a4a5`, "ingenic"), so
  these likely match the Q2's signature. Unconfirmed.
- Drive name: not given; presumably the card's volume label.
- File system: Shanling support uses exFAT (#36; a Shanling reply on the
  M0 Pro Head-Fi thread: "We use exfat on our cards"). FAT32 also named
  in one Head-Fi reply. NTFS not mentioned for these models.
- Known trouble (Head-Fi excerpts, #36): the card sometimes isn't seen in
  USB Storage mode (M0 Pro, M1s); the old M0 drops the Mac link when it
  sleeps; one M0 user fixed dropouts with another cable. A card reader is
  the fallback.

## Music

- Formats, M1 Plus (Shanling's spec page, read 2026-12-07; see "Maker's
  documents" below): ISO, DXD, APE, FLAC, WAV, AIFF, DTS, MP3, WMA, AAC,
  OGG, ALAC, MP2, M4A, AC3, M3U, M3U8, OPUS. All five of QueueSync's
  formats are listed. (This note first credited the list to "Shanling's
  manual as quoted by search"; the manual is a quick start guide with no
  format list.)
- Formats, M0 Pro (Shanling's spec page, read 2026-12-07): DSD (ISO, DSF,
  DFF), DXD, APE, FLAC, **ALAC**, WAV, AIFF, DTS, MP3, WMA, AAC, OGG, MP2,
  M4A, AC3, CUE, M3U. All five are listed. HiFi Oasis's list left ALAC
  out; this note took that as "not listed", and the definition wrongly
  made FLAC the M0 Pro's first choice for Apple Lossless songs.
- Gapless: yes on both (HiFi Oasis).
- Library, M1 Plus: an "Update Library" app, "Scan music now", or scan one
  folder; about 5 minutes for 10,900 tracks (HiFi Oasis). M0 Pro: "Update
  Music" in Settings, manual or automatic (HiFi Oasis). Whether automatic
  runs after a USB disconnect is unknown.
- Order: albums under an artist sort alphabetically (HiFi Oasis). Track
  order inside an album (tag number or file name) is unknown; an M1 Plus
  firmware fixed disc-number sorting for WAV (Head-Fi excerpt).
- Names: on the M0 Pro, file or folder names with leading or trailing
  spaces fail to scan (Head-Fi excerpt).

## Covers

- Embedded art shows (HiFi Oasis). One M1 Plus owner: many ALAC and DSD
  files don't show embedded art (Head-Fi excerpt; no fix found).
- M1 Plus has a "Folder Album Cover" switch (V2.0). Which file names it
  reads (`cover.jpg`, `folder.jpg`) and size limits are unknown. Shanling's
  M2X/M5s notes say album browsing reads "external jpg files"; not stated
  for these two.
- Unlike the Q2, nothing documents a JPEG size limit. Use the Q2's 1000 px
  baseline JPEG until checked.

## Playlists

- **Same scheme as the Q2:** `.m3u` files in `_explaylist_data` at the
  card's root, then Playlist › "..." › Import playlists (Shanling's M0
  notes; HiFi Oasis for both models; an M1 Plus owner on Head-Fi). Export
  from the player creates the folder (HiFi Oasis).
- **Path style differs from what QueueSync writes for the Q2.** Both
  reviews and the Head-Fi owner write paths as `A:\` plus the path from
  the card root, e.g. `A:\Music\Artist\Album\03 - Song.flac`. The Q2
  definition uses `/mnt/mmc/...`. Whether these firmwares also take
  `/mnt/mmc/` or relative paths is unknown. On the old M0, relative `..`
  paths gave "File Not Found" (Head-Fi excerpt).
- `.m3u8` is in the M1 Plus format list (manual, HiFi Oasis); whether
  import reads `.m3u8` or only `.m3u` is unknown. Encoding (UTF-8 or not)
  unknown.
- Quirks: imported lists are sorted alphabetically, new ones added at the
  bottom; no reordering before M1 Plus V2.3 (HiFi Oasis; V2.3 "Added
  playlist sorting"). Re-import behaviour (duplicates or replace) unknown.
- So: playlists on, loading by import, like the Q2, with `A:\` paths.

## Audiobooks and podcasts

- M0 Pro: m4b plays since V1.7 (Shanling); before that owners renamed to
  .m4a (Head-Fi). No chapters or bookmarks; a track resume mode exists
  (HiFi Oasis). Owners asked for a saved place per book (Head-Fi).
- M1 Plus: nothing found on m4b, chapters or resume. An M1s owner reported
  resume-by-position failing after switching folders (Head-Fi).
- No audiobook or podcast view on either. Off until checked.

## Hidden files

- Nothing found for these two. On the old M0, an owner called trouble
  with Mac-created files "definitely a bug" and Shanling said it would
  report it (Head-Fi excerpt); what the bug did is not clear from the
  excerpt. Whether `._*` files show or break the scan is unknown.

## Third-party firmware

- None found for either model (no Q2 Pod equivalent).

## Maker's documents (read 2026-12-07)

Shanling publishes **quick start guides, not full manuals**, for these
two, and neither guide covers formats, covers or playlists.

- **M1 Plus quick start guide** (`M1_Plus-V1.0.pdf`, 24 pages, Chinese,
  English and Japanese; no firmware version printed), linked from
  https://en.shanling.com/download/118 as
  https://en.shanling.com/catlog/M1_Plus-V1.0.pdf . It says:
  - USB Storage is set from the swipe-down quick menu (USB Audio / USB
    Storage / USB DAC switch), then the card shows as a drive. The
    definition's connect steps said System settings › USB Mode; corrected.
  - After disconnecting: "Update Library" › "Scan music now", then songs
    show under All Songs. Matches the definition. Nothing about an
    automatic scan.
  - microSD up to 2 TB; firmware by Wi-Fi (System Setting › System
    Update › Network Update) or from the card's root (› TF card update).
- **M0 Pro: no manual of its own could be read.** The M0 Pro download
  page (https://en.shanling.com/download/95) links
  https://en.shanling.com/catlog/M0Pro.pdf , but that file is the **M0
  Pura** quick start guide (title, model name and text all say M0 Pura).
  It is noted in [SHANLING_M0_PURA.md](SHANLING_M0_PURA.md); for the M0
  Pro it is at best a hint that the same System › USB Mode and System ›
  Update Music steps apply. The page's other links are firmware on Google
  Drive.
- **Spec pages** (images of a spec table): M0 Pro
  https://en.shanling.com/product/429 , M1 Plus
  https://en.shanling.com/product/456 . Both list ALAC and M3U; the M1
  Plus also M3U8. Both: microSD up to 2 TB, no built-in memory named.
- **Not in any Shanling document:** `_explaylist_data`, the import steps,
  `A:\` paths, embedded or `cover.jpg` covers, the track limit, the
  chip. These stay on reviews, firmware notes and Head-Fi excerpts, and
  the definitions mark them as user reports.

## Open questions for a device check

1. USB vendor:product ID and disk name in USB Storage (`0525:a4a5`,
   "File-Stor Gadget" like the Q2?), and the card's drive name.
2. Is the card always visible in USB Storage on a Mac, and does sleep drop
   the connection?
3. Do imported playlists accept `/mnt/mmc/` paths, or only `A:\`? CRLF,
   UTF-8, `#EXT` lines, `.m3u8`?
4. What does re-importing the same playlist do?
5. Track order in an album: tag number or file name?
6. Does ALAC in .m4a play (Shanling lists it for both)?
7. Covers: `cover.jpg`/`folder.jpg` read? Size or progressive JPEG limits?
8. Do `._*` files show or break the scan? Does `.queuesync` show in the
   file browser?
9. Does automatic library update run after USB disconnect?
10. Folders the firmware writes or reserves on the card besides
    `_explaylist_data` and `update.bin`.

## Not read

An M0 Pro manual or quick start (Shanling's link serves the M0 Pura's;
not looked for elsewhere); the Headphone Zone quick start; manuals.plus
pages and the Headfonics review (HTTP 403); Head-Fi threads (bot check;
excerpts only); the reply on the V2.3 forum post (not shown).

## Audiobooks and podcasts (re-check 2026-12-14, #183)

The rule changed: audiobooks or podcasts are on when the maker mentions
them, and a mention of `.m4b` support counts for audiobooks.

- **M0 Pro, release notes (Shanling's download page):** V1.7 "Added
  support of m4b files". So audiobooks are on, in `Audiobooks`. Resume
  Mode (Off / Track / Location) keeps one place for the whole player.
  Shanling's own advanced manual (FW V1.2, linked from its download page)
  has no audiobook wording.
- **M1 Plus:** quick start, firmware V2.1 and V2.3 notes and Shanling's
  intro article: no audiobook, podcast or m4b wording. Stays off.
- **Podcasts:** no mention for either player. Stay off.
