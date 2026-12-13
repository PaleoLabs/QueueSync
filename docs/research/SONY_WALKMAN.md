# Sony NW-A45 / NW-A55 / NW-WM1A / NW-WM1Z (stock firmware): research notes

Checked 2026-12-04 for "Sony NW-A45 / A55 and WM1A / WM1Z players" (#39).
No one on the project has one, so every fact here is 🔶 until a device
check. None of the four runs Android. Sony's later Walkmans do: NW-A100
series (A105, 2019), NW-ZX500, NW-A300, NW-WM1AM2 / WM1ZM2. Those are MTP
players, not part of this note. Defined on 2026-12-11 as `sony.walkman`
with the ZX300 and A30 (see "Re-check, 2026-12-11" at the end).

## Strongest sources

- Sony Help Guides (English):
  NW-A45/A45HN/A46HN/A47: https://helpguide.sony.net/dmp/nwa40/v1/en/index.html
  NW-A55/A56/A57 (A50 series): https://helpguide.sony.net/dmp/nwa50/v1/en/index.html
  NW-WM1A/WM1Z: https://helpguide.sony.net/dmp/nwwm1/v1/en/index.html
- Sony Japan update pages: https://www.sony.jp/walkman/update/A40.html,
  https://www.sony.jp/walkman/update/A50.html,
  https://www.sony.jp/walkman/update/WM1.html
- Sony Australia NW-A45 downloads (firmware dates):
  https://www.sony.com.au/electronics/support/digital-music-players-nw-nwz-a-series/nw-a45/downloads
- Linux kernel `sound/usb/quirks.c` (USB-DAC ID):
  https://github.com/torvalds/linux/blob/master/sound/usb/quirks.c
- Roon forum, M3U on a WM1A (2019-10):
  https://community.roonlabs.com/t/transferring-playlists-from-roon-to-nw-wm1a-is-unnecessarily-complicated/80250
- wampy (interface addon, stock and Walkman One): https://github.com/unknown321/wampy

The three Help Guides read almost the same; the three models share one
software platform (Head-Fi custom-firmware thread, via search summaries).

## Hardware

| | NW-A45 (A40 series) | NW-A55 (A50 series) | NW-WM1A | NW-WM1Z |
|---|---|---|---|---|
| OS | Sony's own (not Android); Linux-based per the community, not confirmed by Sony here | same | same | same |
| Built-in memory | A45/A45HN 16 GB, A46HN 32 GB, A47 64 GB | A55/A55HN/A55L 16 GB, A56(HN) 32 GB, A57 64 GB | 128 GB | 256 GB |
| Card | microSD/SDHC/SDXC (Help Guide); max size not in the Guide | same; a Sony support article (403, read via search) says up to 1 TB | same as A45 | same |
| Track limit | 20,000 total, internal + card ("confirmed to operate normally", A40 Guide) | not read | not read | not read |
| Latest stock firmware | 1.10 (Windows 2017-11-08, Mac 2018-03-15, Sony AU; aptX HD) | 1.02, 2019-08-29 (Sony support; Bluetooth track changes, MP3 time fix) | 3.02, 2019-08-29 | 3.02 |
| USB | Hi-Speed USB 2.0 over the WM-PORT 22-pin connector (all four) | | | |

Released: A40 2017, A50 2018, WM1A/Z 2016 (general knowledge, not
re-checked). The WM1 2.0 update added APE and MQA (Head-Fi, via search
summary). Firmware can't be rolled back (Sony update page).

## Connecting

- **USB mass storage, not MTP.** The Guides tell Mac users to drag files
  in Finder; Finder shows a drive named **WALKMAN** (built-in memory) and,
  with a card in, a second drive "with the microSD card's name" (A40, A50,
  WM1 Guides). wampy's install notes also require internal storage named
  "WALKMAN". So: two drives (#19 covers this).
- **The card's drive name is not given.** Unknown what label an on-device
  format writes.
- **Mode switch:** the A50 Guide has "Using USB Mass Storage mode":
  Settings › Device Settings › USB Connection Settings › Turn On USB Mass
  Storage, as opposed to "USB mode" where the player stays usable (A50
  Guide, TP0002342924). The A40 and WM1 Guides list the same topic (not
  read). **Whether plain plugging-in mounts the drives without this step
  is unclear.** Sony's "not recognized" article also tells users to turn
  on "USB Connection Mode" first, then connect.
- **USB IDs:** vendor `054c` (Sony). The only product ID found is
  `054c:0b8c`, "Sony WALKMAN NW-A45 DAC" in the Linux kernel quirks, i.e.
  USB-DAC mode, **not** storage mode. No storage-mode product ID found for
  any of the four. Chosen by hand until checked.
- **File system:** not stated in any Guide. Sony says format the card on
  the player and not on a computer, and not to format the built-in memory
  from a computer. Head-Fi users report exFAT cards working (via search
  summary). FAT32 vs exFAT on an on-device format: unknown.
- Sony's Mac app is "Content Transfer" (drag from Finder/iTunes into it).

## Music

- Formats (all three Guides): MP3, WMA, FLAC, WAV, AAC/HE-AAC (.m4a,
  .mp4, .3gp), **Apple Lossless (.m4a, .mp4)**, **AIFF (.aif, .aiff,
  .afc, .aifc)**, DSD (.dsf, .dff), APE, MQA (.mqa.flac). A40: FLAC/WAV/
  ALAC/AIFF to 192 kHz; A50 and WM1: to 384 kHz. Files ≥ 4 GB (APE ≥ 2 GB)
  don't play. QueueSync's set: MP3, AAC, ALAC, WAV, AIFF all fine.
- **Folders:** music goes in `MUSIC` at the root of each drive. Don't
  rename root folders; files outside `MUSIC` (or `LEARNING` on A40/A50)
  "may not" play. Up to 8 folder levels play (A40/A50 notes page).
  The WM1 Guide names only `MUSIC`, no `LEARNING`.
- **Library:** a database the player builds itself. After a card goes in
  "the player will start updating the database", ~10 min or more for a
  full card (A50 Guide). wampy mentions a "creating database" bar after
  restart. Where the database lives and what triggers a rebuild after a
  USB session: not stated.
- **Order inside an album (file name vs tag track number): unknown.**
- Duplicates: the same track on internal and card shows twice (A40
  troubleshooting).

## Covers

- A50 and WM1 Guides: name an image after the album's folder (same name,
  keep the extension) and put it in that folder. Baseline JPEG or
  non-interlaced PNG, up to 4096 × 4096. The A40 Finder page doesn't say.
- Embedded art: not covered by the Guides. Unknown whether `folder.jpg`
  or `cover.jpg` is read.

## Playlists

- **M3U yes, on stock.** "Playlists in the m3u format can be managed on
  the" player; playlists from Music Center for PC or iTunes can be
  transferred (A40, A50, WM1 Guides). No firmware version given.
- Playlists live on the drive their tracks are on: a playlist can't mix
  internal and card tracks. Max 999 tracks per playlist. No playlist art.
  On-device playlists can be made, reordered, renamed (A50/WM1 Guides).
- **Where the .m3u must live:** not in the Guides. A Roon user (WM1A,
  2019) found a playlist in its own folder with `../` paths failed;
  removing `../` (paths relative to `MUSIC`, file in `MUSIC`) worked.
  Another user (A55) says relative paths work. A Sony-forum user says
  m3u in an Artist/Album subfolder isn't editable (via search summary).
  Best guess for a device check: `.m3u` in `MUSIC/`, paths relative to it.
- `#EXTM3U` header helped some entries; accented names were flaky (Roon
  thread). An A45 user on 1.10 says a UTF-8 plain-text file worked (via
  search summary). **.m3u8: not confirmed anywhere.**
- Absolute paths: no source.
- Content Transfer moving playlists: not stated by Sony.

## Audiobooks and podcasts

- No `PODCASTS` or `AUDIOBOOKS` folder in any of the three Guides (the
  older NWZ Walkmans had them; not these).
- A40/A50 have a "Language Study" mode for files in `LEARNING`: speed
  control (DPC), A-B repeat, Quick Replay (−10 s, −3 s, +5 s). Per-file
  resume: not mentioned. WM1 has no `LEARNING` in its Guide.
- "Bookmark List" exists (track lists, not a place in a file).
- So: audiobooks and podcasts off, or as music, until a device check.

## Hidden files

- Nothing from Sony on `._*` or `.DS_Store`. A WM1A forum thread on
  duplicated tracks was blamed on the index, not `._` files. Unknown
  whether `._*.mp3` shows as a track.

## Third-party firmware (not part of #39)

- **Walkman One** (MrWalkman): sound-tuning mod for A30/A40/A50/ZX300/
  WM1A/Z; Head-Fi thread ~9,000 posts, ~600 pages. Closed builds from
  one person's site (mrwalkman.com; old .ml domain), no repo, no update
  feed. Fails the #72 bar (one maintainer, no open releases).
- **wampy** (unknown321): Winamp-style UI addon, not a firmware; 157
  stars, one maintainer. Doesn't change files or playlists. Fails #72.
- Neither seems to change folders or M3U handling: stock rules apply.

## Open questions for a device check

1. Storage-mode USB vendor:product ID for each model; does plugging in
   mount drives, or is "USB Mass Storage" needed first?
2. Card drive name after an on-device format; FAT32 or exFAT?
3. Where a synced `.m3u` must sit; relative to `MUSIC` or to the file;
   `.m3u8` and UTF-8 names; are synced playlists read-only?
4. Track order: file name or tag track number?
5. Embedded covers; `folder.jpg`/`cover.jpg`.
6. Do `._*` files show as tracks or break the scan?
7. Resume per file (for audiobooks in `MUSIC` or `LEARNING`)?
8. Does the database rebuild after every USB disconnect, and how long?
9. Does a WM1A/Z behave like the A55 (it should: same platform)?

## Not read

Sony support articles on sony.ca / .com.ph and Sony Community threads
(HTTP 403; some facts above are from search summaries of them, noted);
Head-Fi threads (bot check); the A40/WM1 "USB Mass Storage mode" pages;
"Maximum recordable number of songs" for A50/WM1; Sony OSS pages.

## Re-check, 2026-12-11

A Sonnet verifier read every page of the five English Help Guides (A30,
A40, A50, ZX300, WM1; about 450 pages), Sony Japan's update pages and full
update list, Sony's A35 1.20 page, Linux `quirks.c`, wampy's README and the
Roon thread. Sony AU's page refused (403); Head-Fi and sony.ca weren't
opened, so the 1 TB card size and "USB Connection Mode" stay unverified. I
read the key pages myself (USB mode, Finder transfer, folders, M3U, covers,
card format, database).

**Corrections:**
- **USB mode settled:** every guide: "When you connect the Walkman to a
  computer, the Walkman enters USB Mass Storage mode." The menu step only
  undoes Turn Off USB Mass Storage.
- **SD_CARD:** the Windows USB page names "[WALKMAN] and [SD_CARD]" in the
  A40, WM1, ZX300 and A30 guides (not the A50's). Mac pages: "the folder
  with the name of the microSD card".
- **20,000 tracks** (internal + card): A40, A50 and ZX300 guides; not WM1
  (its table caps MP3 at 20,000) or A30.
- Firmware: A40 1.10 is 2017-11-09; A50 1.02 fixed Bluetooth track
  changes (the MP3 time fix was 1.01, 2018-12-13, with faster database
  creation); A35 1.20 is "Thai text and other issues"; ZX300 2.00
  (2018-10-04): Bluetooth receiver, vinyl processor, peak meter, manual
  album covers; playlist rename isn't in it. WM1 2.00 (2017-11-09) added
  APE and MQA (Sony JP). "Can't be rolled back": no source found.
- **Folder-image covers** came by firmware: WM1 3.00 and ZX300 2.00 (both
  2018-10-04); the A40 and A30 never got them.

**New:**
- Put the card in before connecting, or the Mac won't see it (fix:
  Mount/Unmount SD Card, reinsert, reconnect).
- Card insertion updates the database (10 min or more on a full card).
  Rebuild Database (Settings › Device Settings › Reset/Format) erases the
  playback order and the current track's elapsed time. Removing the card
  erases the playback position, the play queue and card bookmarks.
- "The Walkman may not display cover art depending on the file format"
  (every guide).
- New Playlist only in the A50 and WM1 guides; rename in A50, WM1, ZX300.
- LRC lyrics: same name as the track, UTF-8, up to 512 KB.
- Content Transfer pages list macOS 10.8 to 10.13 only; Finder drag and
  drop is documented as an equal way.
- Not found anywhere: where a transferred `.m3u` goes, path style, `.m3u8`;
  track order; what updates the database after a USB session; `._*` and
  `.DS_Store`; per-file resume; storage-mode USB product IDs.

**Definition `sony.walkman` (`sonyWalkman`, firmware `sonyWalkmanStock`):**
one for all five series (same platform, same folder and playlist rules;
formats differ only outside QueueSync's set). Two drives: Built-in
(`WALKMAN` by volume name) and Card (by elimination; `SD_CARD` unchecked on
a Mac). Music in `MUSIC`: MP3, AAC, ALAC, FLAC, WAV, AIFF. Covers inside
the songs, 600 px (Sony's folder picture is named after the album folder,
which QueueSync can't write). `LEARNING` reserved. FAT32 and exFAT
accepted (not documented). Playlists off at first: Sony doesn't say where
`.m3u` files go, and the best guess (`MUSIC`) needed #180. Audiobooks,
podcasts and photos off. No USB signature. Device checks: DEVICE_CHECKS §29.

**Built, 2026-12-13 (#206):** playlists on, untested, as for Sony's Android
Walkmans (#180) but with these models' own evidence: `.m3u` (Sony's guides
name only m3u; `.m3u8` unconfirmed), UTF-8 without a BOM (the A45 owner's
plain UTF-8 file), `#EXTM3U`/`#EXTINF` (helped in the Roon thread),
directly in `MUSIC`, songs relative to it (the WM1A owner's working
layout), on each drive. The definition's `appNote` says on the Music tab
that this is untested. An owner's report with proof would settle it.
