# Checks to Do on a Real Q2

**Status:** sections 1–7 were run on a real Q2 with **Q2 Pod** firmware for
v0.1.0, and most pass. **Not yet tested on a device:** backing up and
restoring Q2 Pod's data (section 6), the audiobook, podcast, photo and cover
checks (sections 8–11), and the open **Shanling stock** items below.

Some of QueueSync's firmware details come from documentation (Shanling's Quick
Start Guide and Q2 Pod's docs and user guide, release 1.8.5) rather than from a
device. The items below still need confirming on a real Q2, especially on
**stock** firmware. Work through them once for **Q2 Pod** and once for
**stock**, then update the Q2's file,
`PlayerDefinitions/players/shanling.q2.json` (then `swift run make-players`): the fact itself, and that
feature's `featureFacts` entry (and the reason in
[research/SHANLING_Q2.md](research/SHANLING_Q2.md)) (`.checkedOnDevice`, with the date), then
regenerate the capability table in COMPATIBILITY.md (docs/CODE_GUIDE.md › "Adding a
player"). Reports from owners are welcome: see
[CONTRIBUTING](../CONTRIBUTING.md).

## 1. Songs scan and play

1. Sync a few albums, eject, unplug.
2. On the Q2: Library → Update Library → Scan music now (stock: Local Songs →
   Update Library → Scan music now).
3. Check:
   - [ ] Albums, artists and track order look right (tags, not folder names).
   - [ ] Multi-disc albums show as one album.
   - [ ] Album art shows.
   - [ ] Names with accents or non-English characters display correctly.
   - [ ] No “._” or broken entries appear.

**Stock firmware, 2026-12-02:** albums and artists come from the tags,
multi-disc albums show as one album, album art shows (slower to load than on
Q2 Pod, which looks like stock caching it), and there are no “._” or broken
entries. **Still to check on stock:** track order looked wrong, but which
view and what order it used weren't noted (QueueSync names files `01 Title` /
`2-03 Title`, so neither tags nor names should mislead it); accented names
(no such music on the test card).

**Q2 Pod, 2026-12-03:** old ID3v2.2 tags are read only up to the cover
picture, and any tag stops at an empty frame, so some old MP3s show under
Unknown Artist (details in
[research/SHANLING_Q2.md](research/SHANLING_Q2.md#q2-pod)). Converting their
tags in Music fixes them (to None, then v2.3, for an empty frame).
**Still to check on stock.**

## 2. Playlist format

The current guess (`PlaylistFormat.documentedQ2Format`):

| Setting | Current value |
| --- | --- |
| Folder | `_explaylist_data/` at the card root |
| Extension | `.m3u` |
| Encoding | UTF-8, no byte-order mark |
| Line endings | CRLF |
| Header lines | `#EXTM3U`, and `#EXTINF:<seconds>,<Artist> - <Title>` per song |
| Paths | `/mnt/mmc/Music/<Artist>/<Album>/<file>` |

**Confirmed on Q2 Pod 1.8.9 (2026-11-21):** all 32 of QueueSync's playlists,
some with thousands of songs, imported with no problems.

What the Q2 itself writes when it exports a playlist (for comparison): UTF-8,
CRLF, no `#EXTM3U` or `#EXTINF` lines, and Windows-style paths such as
`A:\Music\Artist\Album\01 Song.mp3`. Both styles import. QueueSync keeps
its own style (with song info), by choice. Export writes
`_explaylist_data/<playlist name>.m3u`, replacing a file with that name,
including one of QueueSync's (the next sync rewrites it).

- [x] Stock firmware: QueueSync's playlists import the same way (2026-12-02).

## 3. Menu wording

- [ ] Stock firmware: the exact menu path for importing playlists (the
      reminder currently says “open Playlists and choose Import”). Not
      noted on 2026-12-02; check next time the Q2 is on stock.
- [x] Where each firmware shows its version: stock, System Setting →
      About (V1.36, 2026-12-04); Q2 Pod, System settings → About,
      “CFW. Version”.

## 4. USB connection

- [x] With the quick-access switch on **USB Storage**, the card mounts on the
      Mac and QueueSync recognizes it as the same card as in a card reader (same
      volume ID). Stock, 2026-12-02.
- [x] Eject from QueueSync works while the Q2 is connected. Stock, 2026-12-02.

## 5. Telling the firmware apart over USB

Neither firmware records its version on the card, so the only other way to
tell them apart is what the Q2 reports over USB (USB Storage mode).

Stock **V1.36**, read 2026-11-21 with `system_profiler SPUSBHostDataType`
and `ioreg`:

| Field | Value |
| --- | --- |
| USB vendor / product ID | `0x0525` / `0xa4a5` (Linux USB storage gadget) |
| USB manufacturer / product | `ingenic` / `composite-storage` |
| USB serial number | `ingenic-storage` |
| USB product version (`bcdDevice`) | `0x0100` |
| SCSI vendor / product / revision | `Linux` / `File-Stor Gadget` / `0510` |

- [x] Read the same fields on Q2 Pod: on Q2 Pod 1.9.8 every field matches
      stock (2026-12-04), so QueueSync can't tell the firmwares apart on
      connect; you say which at setup.
- [x] QueueSync's device header says **Connected by USB** for the Q2 on a
      cable (confirmed on Q2 Pod, 2026-11-21).
- [x] It says **In a card reader** for the card in a reader (2026-12-02).

## 6. Q2 Pod data on the card

- [ ] After rating a song, scrobbling and saving a radio favorite on the
      Q2, `.ratings.tsv`, `.scrobbler.log`, `.scrobble.ini` and
      `Radio/favorites.m3u` appear on the card (paths from Q2 Pod's docs).
- [ ] After **Restore…** onto a fresh card and a restart, Q2 Pod shows the
      restored ratings, favorites and EQ presets.

- [x] Stock firmware: whether its album grid (Album Wall) needs anything
      to show new `cover.jpg` files beyond the library scan. It doesn't
      (2026-12-02): no missing covers after the scan, though they load more
      slowly than on Q2 Pod.

- [ ] Stock firmware: do files in `Audiobooks/` or `Podcasts/` (left from
      Q2 Pod) show up among stock's songs? Matters for Q2-Sync#149 / #46.
      Not noted on 2026-12-02.
- [x] Stock firmware: the Audiobooks, Podcasts and Photos tabs say Q2 Pod
      is needed (2026-12-02).

## 7. Installing firmware

- [x] Stock firmware: the menu is **System Setting → System Update → TF card
      update** (confirmed 2026-12-02).
- [x] After a TF card update, is `update.tar` still on the card? Yes
      (2026-12-02): it stays until the next sync, when QueueSync asks whether
      the update finished and removes it on Yes.
- [x] Stock → Q2 Pod and Q2 Pod → stock both work with the file QueueSync
      copied (2026-12-04): Q2 Pod 1.9.8 → stock V1.36 → Q2 Pod 1.9.8. Each
      time, reconnecting asked whether the update finished; Yes switched the
      card's firmware and removed `update.tar`.
- [x] Stock files (2026-12-04): Shanling's zip passes the check and is saved
      on the Mac (General tab: Show in Finder, Delete…); a Q2 Pod
      `update.tar` chosen as stock is refused. Installing Q2 Pod with no
      stock saved asks to save it first; Don't ask again and Ask Again work.
- [x] Device › Check for Firmware Updates is dimmed on stock and works on
      Q2 Pod (2026-12-04).
- [ ] The setup window shows no stock firmware box, whichever firmware is
      chosen (#94). Test with a spare card or USB stick (choose Shanling
      Q2 › Q2 Pod, then Later), not by forgetting the Q2.
- [ ] R1 with no stock saved: Install Firmware › Sonix asks to save stock
      first; **Download HiBy's Firmware** downloads, checks and saves it,
      then Continue to Sonix. The HiBy (stock) tab offers the same button
      (#93, #94).
- [x] R1 on HiBy's stock firmware 1.6 (2026-12-16, #24): new and changed
      playlists in `playlist_data` come in only with **Load playlist**;
      their `../` paths and forward slashes work; **About** gives the
      version.

## 8. Audiobooks (Q2 Pod)

1. Choose a few books on the Audiobooks tab, including one with chapters, sync,
   eject, then update the library on the Q2.
2. Check:
   - [ ] Each book shows under Library › Audiobooks, with its chapters.
   - [ ] Q2 Pod keeps your place in a book after you stop and come back.
   - [ ] A long `.m4b` (over 10 hours, under 2 GB) plays and seeks.

## 9. Podcasts (Q2 Pod)

1. Choose a show and some episodes on the Podcasts tab, sync, eject, update the
   library.
2. Check:
   - [ ] Each show shows under Library › Podcasts, with its episodes, and
         none of them appear among the music albums and artists (Q2 Pod
         1.3.0 or later).
   - [ ] An episode stopped after its first 30 seconds resumes where it
         stopped.

## 10. Photos (Q2 Pod)

1. Sync **All photos and albums**, including an album with more than 500
   photos, eject, then open Photos on the Q2.
2. Check:
   - [ ] Each album shows as its own folder, and All Photos shows everything.
   - [ ] Every copied photo opens and is the right way up (they're sized for
         the Q2's screen, so none is over 6 MB or 4096 pixels).
   - [ ] An album stops at 500 photos, as the sync preview warns.
   - [ ] With more than 200 albums, which ones Q2 Pod shows.
   - [ ] With less than 16 MB free on the card, what Photos does.

## 11. Covers

- [ ] Q2 Pod shows each audiobook's and show's `cover.jpg` in its folder list
      and on Now Playing.
- [ ] A cover that hasn't changed isn't written again on the next sync (its
      file date stays the same).

## 12. HiBy R1

The R1's checklist and results are in
[research/HIBY_R1.md](research/HIBY_R1.md) › "Device checklist". Everything
passed on **Sonix 1.3.3** (2026-12-01). On **HiBy's stock firmware 1.6**
(2026-12-16, #24), music, covers and every playlist style work, and
playlists need *Load playlist*. The kit comes from
`Scripts/make-r1-check-kit.sh`. Still open on stock:

- [ ] A sync from QueueSync with a playlist: Sync Complete shows the Load
      playlist step, and the playlist plays after it.
- [ ] Whether the library updates by itself after unplugging.
- [ ] The 5,800-file library limit, and where the library database lives.

## 13. Players with built-in memory and a card

Four researched players show up on the Mac as two drives (docs/PLAYERS.md
§7.1). All four are defined with both drives now (Rockbox on the Sansa
Clip+ and Clip Zip first: research in
[research/ROCKBOX_CLIP.md](research/ROCKBOX_CLIP.md)); none
of the four has been in a project member's hands, so every row is 🔶. For
each player, with both drives connected by USB (read the identities with
`ioreg -p IOUSB -l` and `diskutil info`):

| Check | Sansa Clip+ / Clip Zip (Rockbox) | Innioasis Y2 (#31) | Sony NW-A45 / A55, WM1A / WM1Z (#39) | Cowon Plenue D2 (#43) |
|---|---|---|---|---|
| Built-in drive's volume name and disk model | model `Internal Storage` (Rockbox source) | ❓ | volume `WALKMAN` (Sony manual) | ❓ |
| Card drive's volume name and disk model | model `SD Card Slot` (Rockbox source) | ❓ | ❓ | ❓ |
| Both drives on one USB device (same location ID) | expected: two LUNs | ❓ | ❓ | ❓ |
| USB IDs, manufacturer and product strings | `0781:74d1` / `0781:74e5`, `Rockbox.org`, `Rockbox media player` | ❓ | ❓ | ❓ |
| Mount path of each drive on the player | `/` and `/<microSD1>` | `/storage/sdcard0` and `/storage/sdcard1` (launcher) | ❓ | ❓ |
| Leaves storage mode only after both drives are ejected | ❓ | ❓ | ❓ | ❓ |
| The library lists music from both drives | expected: database scans `/` | ❓ | ❓ | ❓ |

Then, on the Clip+ / Clip Zip: setup asks nothing ("Which drive is this?"
answered by the disk models), one sync covers both drives, a playlist on the
card opens from `<microSD1>/Playlists`, covers show on the Clip Zip, and
Automatic Resume keeps the place in an audiobook. Update the definitions'
`featureFacts` and the table in COMPATIBILITY.md as above.

## 14. Rockbox on the iPod 5th generation (#52)

Defined from Rockbox's source (research in
[research/ROCKBOX_IPOD_VIDEO.md](research/ROCKBOX_IPOD_VIDEO.md)). Checked
on 2026-12-03 and 2026-12-04 on a 5.5G (30 GB). The maintainer has two 5.5G iPods. Install Rockbox with Rockbox Utility
(the iPod must be formatted for Windows: restoring erases it), then, with
Rockbox's USB screen up:

| Check | Expected (Rockbox source) | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | `05ac:1209`, `Rockbox.org`, `Rockbox media player` | ✅ as expected |
| Disk vendor and model (`ioreg -r -c IOMedia -l`) | the hard drive's (or flash mod's) ATA name | ✅ `TOSHIBA MK3008GAL` (original 30 GB drive) |
| Block size | 2048 (the FAT volume's) | ⚠️ 512: this iPod's FAT volume was made with 512-byte sectors. Nothing in the catalog depends on it |
| `diskutil list`: scheme, partitions | Master Boot Record; the firmware partition hidden, one FAT32 volume | ✅ |
| Volume name | the iPod's name, 11 characters, upper case | ✅ `IPOD` (mounted as `IPOD 1` beside an Apple-firmware iPod named `iPod`) |
| No "Card Format" warning in setup or on the device page | none (`keepsFirmwarePartition`) | ✅ |
| In Apple's disk mode (Select + Play at start) | not recognised as the Rockbox iPod; a set-up iPod still known by its volume | ✅ known by its Card ID, can sync and eject; the header said "In a card reader"; now "Connected" (#64) |

Then a full sync: music in Files and (after Initialize Now, then Update Now) Database, a
playlist from `/Playlists`, covers in Now Playing on the standard theme,
Automatic Resume in an audiobook, `iPod_Control` untouched and not offered
as card-only music, eject and leaving USB mode. ✅ all of these: 88 songs,
1 playlist, 37 covers, one audiobook that resumed, a podcast that synced
and played; reconnecting asks nothing. In Rockbox's playlist viewer, songs show by file name ("02
Sledgehammer") unless its Track Display setting is changed (now on the
Rockbox Help pages). A title ending in ".mp3" showed it in the file name
("01 Custard Pie.mp3"); file names now drop it (#65), not yet checked on
the iPod.

## 15. Rockbox on the HiFi Walker H2 / Surfans F20 (#29, #35)

Defined from Rockbox's source (research in
[research/ROCKBOX_EROSQ.md](research/ROCKBOX_EROSQ.md)); every row is 🔶.
No one on the project has one (an AIGO Eros Q, Eros K or AGPTek H3 checks
the same). Install Rockbox as Rockbox's manual says (bootloader as
`update.upt` through the stock *Firmware Update*, then the `erosqnative`
build unzipped onto a FAT32 card), then, with Rockbox's USB screen up:

| Check | Expected (Rockbox source) | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | `c502:0023`, `Rockbox.org`, `Rockbox media player` | ❓ |
| Disk vendor and model (`ioreg -r -c IOMedia -l`) | `Rockbox`, `Internal Storage` (the card) | ❓ |
| `diskutil list`: scheme, partitions | Master Boot Record, one FAT32 volume | ❓ |
| Recognised as "HiFi Walker H2 / Surfans F20", not "Other Rockbox player" | yes | ❓ |
| Started into the stock firmware (USB Mode › USB) | same IDs, not recognised as the Rockbox player | ❓ |
| Stock (#54), chosen by hand as HiFi Walker (stock): music syncs to `Music/` and shows after Music Scan | yes; no covers, playlists, audiobooks or podcasts | ❓ |
| Stock: manufacturer and product strings (for a stock signature) | unknown | ❓ |

Then a full sync: music in Files and (after Initialize Now, then Update Now) Database, a
playlist from `/Playlists`, covers in Now Playing, Automatic Resume in an
audiobook, eject and leaving USB mode. Then update the definition's
`featureFacts` and sources and the table in COMPATIBILITY.md.

## 16. Innioasis Y1 on stock (#30)

Defined minimally from Innioasis's docs (research in
[research/INNIOASIS_Y1.md](research/INNIOASIS_Y1.md)); every row is 🔶 or
❓. No one on the project has one. Turn on USB storage, then:

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | unknown (MediaTek, 0x0E8D?) | ❓ |
| Disk vendor and model (`ioreg -r -c IOMedia -l`) | unknown | ❓ |
| `diskutil list`: scheme, file system | unknown (FAT32?) | ❓ |
| Root folders on the card | `Android`, `LOST.DIR` and others, reserved | ❓ |
| ALAC plays | unknown: not in Innioasis's format lists (off) | ❓ |
| WAV and AIFF show titles, not file names | no: the music app reads no tags from them (Innioasis); off, converted to FLAC | ❓ |
| Plain `.m4b` in `Audiobooks` keeps your place | unknown | ❓ |
| Library after unplugging | updates by itself? | ❓ |
| Import M3U: folder, path style | unknown (off) | ❓ |
| `cover.jpg` or embedded art only | embedded only (better-Y mod; Innioasis says nothing); on, inside the songs | ❓ |

With the USB identity, add a signature so it's recognised. Then turn on
what passed, update `featureFacts` and sources and the table in COMPATIBILITY.md.

## 17. Innioasis Y2 on stock (#31)

Defined minimally from Innioasis's docs (the Y1's text) and users' reports (research in
[research/INNIOASIS_Y2.md](research/INNIOASIS_Y2.md)); every row is 🔶 or
❓. No one on the project has one. QueueSync syncs to the built-in memory
and the card, each its own drive (#58), asking which is which. Connect it,
turn on USB storage, then:

| Check | Expected | Seen |
|---|---|---|
| Asks to turn on USB storage, like the Y1 | yes (Innioasis's Y2 pages) | ❓ |
| Drives on the Mac: built-in memory and card as two disks? Volume name and disk model of each (`diskutil info`, `ioreg -r -c IOMedia -l`) | two (8 GB built in, card) | ❓ |
| Both drives on one USB device (same location ID) | unknown | ❓ |
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | unknown (MediaTek, 0x0E8D?) | ❓ |
| `diskutil list`: scheme, file system of each drive | FAT32 or exFAT | ❓ |
| Root folders on each drive | `Android`, `LOST.DIR`, `Themes`, `Playlists` and others, reserved | ❓ |
| Free space on the built-in memory for music | under 8 GB: Android's share unknown | ❓ |
| Music, books and podcasts on the built-in memory show in the library; books keep your place in `Audiobooks` | yes (the launcher reads `/storage/sdcard0/Audiobooks`) | ❓ |
| FLAC plays with tags | yes (Innioasis); on (#129) | ❓ |
| WAV and AIFF show titles, not file names | no: the music app reads no tags from them (Innioasis); off, converted to FLAC | ❓ |
| ALAC plays | unknown: not in Innioasis's format lists (off) | ❓ |
| Plain `.m4b` in `Audiobooks` keeps your place | unknown | ❓ |
| Library after unplugging | updates by itself? | ❓ |
| Import M3U (3.1.7 or later): folder, path style | absolute `/storage/...` paths? (off) | ❓ |
| `cover.jpg` or embedded art only | embedded only (launcher decompile; Innioasis says nothing); on, inside the songs | ❓ |

Put the drive answers in the Innioasis Y2 column of §13's table too: a
volume name or disk model for each drive lets setup tell them apart
without asking. With the USB identity, add a
signature so it's recognised. Then turn on what passed, update
`featureFacts` and sources and the table in COMPATIBILITY.md.

## 18. Snowsky Echo Mini on stock (#33)

Defined minimally from FiiO's firmware notes, its quick start guide and
users' reports (research in [research/SNOWSKY.md](research/SNOWSKY.md));
every row is 🔶 or ❓. No one on the project has one. QueueSync syncs only
to the card for now. Connect it, choose data transfer when it asks, then:

| Check | Expected | Seen |
|---|---|---|
| Asks USB DAC or data transfer on connect (V2.4.0 or later) | yes | ❓ |
| Drives on the Mac: volume name and disk model of each (`diskutil info`, `ioreg -r -c IOMedia -l`) | two: built-in `ECHO MINI` and the card | ❓ |
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | unknown (Rockchip?) | ❓ |
| `diskutil list`: scheme, file system of the card | FAT32 or exFAT | ❓ |
| Root folders the player makes on the card | unknown (none reserved) | ❓ |
| MP3, AAC (`.m4a`), FLAC and WAV play; ALAC, AIFF | MP3, AAC, FLAC, WAV yes (FiiO's spec); ALAC, AIFF not listed (off) | ❓ |
| Albums play in track order (file names start "01 ") | yes | ❓ |
| Embedded art from Apple Music shows (cover display on in Music settings) | square JPEG, 500 or 600 px | ❓ |
| No `._` files left in `Music` or `.queuesync` after a sync | none | ❓ |
| File Browser → refresh media library finds new music | yes | ❓ |
| M3U (V4.0.0 or later): folder, path style, `.m3u` or `.m3u8` | unknown (off) | ❓ |
| Where it plays from: card path on the player (for playlist paths) | unknown (`/` for now) | ❓ |

With the USB identity, add a signature so it's recognised. Then turn on
what passed, update `featureFacts` and sources and the table in COMPATIBILITY.md.

## 19. Snowsky Echo and Disc on stock (#37)

Defined like the Echo Mini (§18) from FiiO's spec pages, FAQs, firmware
notes, quick start guides and users' reports (research in [research/SNOWSKY.md](research/SNOWSKY.md));
every row is 🔶 or ❓. No one on the project has one. Do §18's checks on
each, then:

| Check | Echo expected | Disc expected | Seen |
|---|---|---|---|
| Asks USB DAC or data transfer (storage) on connect | unknown | no: Settings → Working Mode → Storage Mode (FiiO's FAQ) | ❓ |
| All five formats and FLAC play | — (no ALAC, no AIFF) | yes (FiiO's spec) | ❓ |
| Drives on the Mac | two: built-in `ECHO` and the card | the card only? (FiiO's spec and FAQ: card; its product page: 8 GB built in) | ❓ |
| Embedded art shows with ID3v2.4 tags, or only v2.3 | only v2.3 | unknown | ❓ |
| `folder.jpg` (600 px) shows for an album whose songs have no art | not written | yes, V2.57 or later (FiiO: external covers, file name not given) | ❓ |
| Playlists play in the M3U's order (V2.40 or later) | — | users report file-name order | ❓ |
| How the library updates after a sync | unknown (refresh in File Browser?) | by itself when the card goes in; Settings → Update Music Library (FiiO) | ❓ |
| Root folders the player makes on the card | unknown (none reserved) | `Playlists` (reserved) | ❓ |

With the USB identity, add a signature so it's recognised. Then turn on
what passed, update `featureFacts` and sources and the table in COMPATIBILITY.md.

## 20. Snowsky Echo Nano on stock (#79)

Defined like the Echo (§19) from FiiO's changelog, parameters page and FAQ
and reviews (research in
[research/SNOWSKY_ECHO_NANO.md](research/SNOWSKY_ECHO_NANO.md)); every
row is 🔶 or ❓. No one on the project has one. Do §18's checks, then:

| Check | Expected | Seen |
|---|---|---|
| USB data or DAC: asked on connect, or set on the player | unknown | ❓ |
| Drives on the Mac | the card, maybe also a small built-in drive | ❓ |
| Shows album art (embedded or a file) | no (0.91-inch OLED) | ❓ |
| Plays AAC and Apple Lossless `.m4a` | AAC yes, ALAC unknown | ❓ |
| Albums play in track order | yes (track number, then file name) | ❓ |
| How the library updates after a sync | unknown (refresh media library?) | ❓ |
| Root folders the player makes on the card | unknown (none reserved) | ❓ |

With the USB identity, add a signature. If it shows art, turn covers on
(embedded or a file, by what it reads).

## 21. Shanling M0 Pro and M1 Plus on stock (#36)

Defined from Shanling's spec pages, M1 Plus quick start guide and
firmware notes, and from reviews (research in
[research/SHANLING_M0PRO_M1PLUS.md](research/SHANLING_M0PRO_M1PLUS.md));
every row is 🔶 or ❓. No one on the project has one. Shanling's documents
say nothing about playlists or covers, so those rows rest on reviews.

| Check | Expected | Seen |
|---|---|---|
| USB identity in USB Storage | maybe the Q2's (`0525:a4a5`, "File-Stor Gadget") | ❓ |
| Card always shows on a Mac; sleep drops the link | owners report trouble | ❓ |
| M1 Plus: USB Storage set from the swipe-down menu | yes (quick start guide) | ❓ |
| Imported playlists with `A:\` paths play | yes (reviewers) | ❓ |
| `/mnt/mmc/` or relative paths also work | unknown | ❓ |
| `.m3u8` imports; UTF-8 names | unknown | ❓ |
| Re-import replaces a playlist or adds a copy | unknown | ❓ |
| Covers inside songs show (AAC, MP3, FLAC; ALAC on the M1 Plus) | yes; ALAC disputed | ❓ |
| A `cover.jpg` beside the songs shows | unknown (M1 Plus "Folder Album Cover") | ❓ |
| Both play Apple Lossless `.m4a` | yes (Shanling's spec pages) | ❓ |
| `._` files hidden or break the scan | unknown | ❓ |

If its USB identity is the Q2's, the setup window must ask which player
(as for any two players that look the same); a disk or volume name may
tell them apart. If cover files show, switch covers to `both` or
`folderImage`.

## 22. HiBy R3 II (2025) and R3 Pro II on stock (#34)

Defined from HiBy's guides, specs, firmware notes and X1600E FAQ like the
R1 on stock (§12) (research in [research/HIBY_R2_R3_II.md](research/HIBY_R2_R3_II.md));
every row is 🔶 or ❓. No one on the project has one.

| Check | Expected | Seen |
|---|---|---|
| R3 Pro II USB identity | `32bb:0101`, "R3 Pro II", disk "R3 Pro II U-DISK" (Sonix source) | ❓ |
| R3 II (2025) USB identity | unknown (probably `32bb:0101`) | ❓ |
| The card mounts with USB working mode Device alone (no USB device mode setting) | yes (HiBy's guides for these two, as the R1) | ❓ |
| Playlists in `playlist_data` with relative `..\` paths play | yes (as the R1) | ❓ |
| Playlists load by themselves, or need Load playlist | unknown | ❓ |
| 500 px `cover.jpg` shows | yes | ❓ |
| Automatic library update after unplugging | if Music update mode is Automatic | ❓ |
| Root folders the player makes on the card | unknown (`Playlist` reserved, as the R1) | ❓ |

With the R3 II (2025)'s identity, add a signature. If playlists only work
beside their songs, the playlist folder rule needs a design change.

## 23. Partition scheme on the Q2 (#152)

Every built-in definition's partition scheme (Master Boot Record for the
Q2, the Clips, the H2 and other Rockbox players) comes from research, so a
card on another scheme gets only a grey note. To make it a warning for the
Q2, put a card erased in Disk Utility as **ExFAT** with Scheme **GUID
Partition Map** in the Q2 (back up the card first):

| Check | Expected (research) | Seen |
|---|---|---|
| The Q2 lists and plays music copied to a GUID Partition Map card | no | ❓ |

If the Q2 doesn't read it, set `partitionSchemeVerifiedOnDevice` to `true`
in its storage. If it does, drop the Q2's `partitionScheme`: it reads any.

## 24. Budget MP3 players on stock: AiMoonsa B27, AGPTEK M3, Ruizu X02 (#77)

Defined on the `budget-mp3-actions` family base from the makers' manuals
(research in
[research/BUDGET_MP3_PLAYERS.md](research/BUDGET_MP3_PLAYERS.md)); every
row is 🔶 or ❓. No one on the project has one. A report with proof
(what the Mac showed, a photo of the screen) from an owner on the player
list's GitHub page outweighs the manuals: change that player's file, and
the base only when two players agree. Do §18's checks, then:

| Check | Expected | Seen |
|---|---|---|
| USB vendor:product ID and disk strings (System Information) | unknown; maybe one Actions ID for all | ❓ |
| Drives on the Mac with a card in | two on the M3 and X02 (built-in and card); the B27 unknown | ❓ |
| Mass storage, not MTP (the B27's manual says "portable device") | mass storage | ❓ |
| FAT32 and exFAT cards both read; a Mac-formatted exFAT card works | yes (exFAT in the A02's manual) | ❓ |
| Plays FLAC above 48 kHz or 16 bits | unknown; the A02's manual says 48 kHz at most | ❓ |
| Plays AAC in `.m4a` (the M3 lists AAC-LC) | no on the B27 ("not M4A"); M3 unknown | ❓ |
| Albums play in track order (file names start with the track number) | yes (sorted by name) | ❓ |
| New songs show after Update Playlist (B27, M3) or Update Card Data (X02) | yes | ❓ |
| Shows album art (embedded or a file) | unknown (not in the manuals) | ❓ |
| `._` files show as songs or break the library update | unknown (QueueSync removes them) | ❓ |
| Reads `.m3u` playlists | no (none in the manuals) | ❓ |
| Root folders the player makes on the card (recordings) | unknown (none reserved) | ❓ |

With the USB identity, add a signature. If one plays 24-bit or 96 kHz
FLAC wrongly or skips it, give that player `maximumSampleRate` or
`maximumBitDepth`; if two do, move it to the base.

## 25. HiBy OS players from other makers: TempoTec Variations V1 and V3 Blaze, Hidizs AP80 Pro-X and Pro Max, Surfans F28 (#75, #74, #139, #172)

The two TempoTecs and the AP80 Pro Max are on the `hiby-os-x1600e` family
base (TempoTec puts the V3 Blaze on the X1600E; the V1's chip is only
"most likely"; the Pro Max's X1600E is in Hidizs's manual). The
AP80 Pro-X (X1000) and F28 (X1000E) stand alone: no platform
documentation for the X1000E exists, so nothing is shared. Research in
[research/TEMPOTEC_V1_V3.md](research/TEMPOTEC_V1_V3.md),
[research/HIDIZS_AP80_PRO_X.md](research/HIDIZS_AP80_PRO_X.md),
[research/HIDIZS_AP80_PRO_MAX.md](research/HIDIZS_AP80_PRO_MAX.md) and
[research/ANDROID_BUDGET.md](research/ANDROID_BUDGET.md) (Surfans F28).
No one on the project has one; an owner's report with proof outweighs
these. Do §18's checks, then:

| Check | Expected | Seen |
|---|---|---|
| USB vendor:product ID and disk strings in Storage mode | unknown; maybe HiBy's `32bb` | ❓ |
| The Storage choice and its menu path on each | V1 unknown path; V3 Blaze USB device mode; AP80 Pro-X USB mode; AP80 Pro Max USB Device Mode; F28 USB Mode | ❓ |
| V1 and F28: Apple Lossless in `.m4a` plays | unknown (V1: not listed; F28: "M4A" listed) | ❓ |
| V3 Blaze: all five formats play | yes, like the V3 | ❓ |
| AP80 Pro Max: all five formats play | yes (HiFi Oasis, a review) | ❓ |
| V1, V3 Blaze and AP80 Pro Max: `.m3u` in `playlist_data` with relative paths shows, after Update database, Song Scan or Load playlist | yes | ❓ |
| AP80 Pro-X: `.m3u` in `playlist_data` with `A:\` paths shows; a folder QueueSync made works | yes; one owner says make a playlist on the player first | ❓ |
| F28: which playlist files *My playlist* exports, and where | unknown (playlists off) | ❓ |
| Covers: V1 350 px `cover.jpg`; V3 Blaze, AP80 Pro-X and Pro Max 500 px `cover.jpg`; F28 embedded | shows | ❓ |
| AP80 Pro Max: an exFAT card takes a firmware update (`update.upt`) | unknown; the manual asks for FAT32 | ❓ |
| Albums play in track order | unknown | ❓ |
| `._` files show as songs | unknown (QueueSync removes them) | ❓ |

With the USB identity, add a signature. If the F28's exported playlists
show a format, turn its playlists on.

## 26. Android players in a card reader: FiiO, HiBy, Sony, Shanling, iBasso, Astell & Kern, Cayin, Innioasis G3 and Other Android player (#131, #132, #134, #133, #135, #136, #137, #138, #69)

Defined on the `android-card-reader` family base from FiiO's, HiBy's,
Sony's, Shanling's, iBasso's, Astell & Kern's, Cayin's, Innioasis's and Android's documentation ([research/ANDROID_FIIO.md](research/ANDROID_FIIO.md),
[research/ANDROID_HIBY.md](research/ANDROID_HIBY.md),
[research/ANDROID_SONY.md](research/ANDROID_SONY.md),
[research/ANDROID_SHANLING.md](research/ANDROID_SHANLING.md),
[research/ANDROID_IBASSO.md](research/ANDROID_IBASSO.md),
[research/ANDROID_ASTELL_KERN.md](research/ANDROID_ASTELL_KERN.md),
[research/ANDROID_CAYIN.md](research/ANDROID_CAYIN.md),
[research/ANDROID_BUDGET.md](research/ANDROID_BUDGET.md),
[research/ANDROID_GENERAL.md](research/ANDROID_GENERAL.md)). No one on the
project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| A card formatted by the player mounts in a card reader; format | FAT32 or exFAT | ❓ |
| FiiO JM21, M21, M23: Apple Lossless and AIFF play | yes (only the M27's page lists them) | ❓ |
| FiiO: `.m3u` at the top of the card shows under Folder, and its songs play | yes (FAQ for the JM21 and M21) | ❓ |
| FiiO: `/storage/external_sd` paths work on Android 10 and 13, and on the M27 | unknown; try relative paths if not | ❓ |
| FiiO: `cover.jpg` shows, without turning on Use cover image in the same folder | shows with it on (FiiO Music 3.3.0's notes); its default is unknown | ❓ |
| FiiO: new songs show without Scan for music | unknown | ❓ |
| FiiO: the 60-second scan filter is off by default | unknown | ❓ |
| FiiO Music keeps your place in a long file; `.m4b` plays | unknown (audiobooks off) | ❓ |
| HiBy: `.m3u` at the top of the card with relative paths imports, and its songs play | yes (owners); HiBy's guide says same folder as the songs | ❓ |
| HiBy: "Create playlists based on m3u files while scanning" does the same | yes | ❓ |
| HiBy: a playlist name over 20 characters imports whole | unknown (the limit is for playlists made in the app) | ❓ |
| HiBy: the 60-second and 500 KB scan filters are on at first | yes | ❓ |
| HiBy: `cover.jpg` shows | yes (HiBy's guide) | ❓ |
| Sony: QueueSync's `.m3u8` (BOM, `#EXTINF`) directly in `Music` shows under Playlists, and its songs (paths from `Music`) play | yes (a Mac playlist app's maker, NW-A300 card); untested, the Music tab says so (#180) | ❓ |
| Sony: those playlists show without Update database | unknown | ❓ |
| Sony: favorites, and the card's songs in playlists made on the Walkman, survive a sync | no (Sony's guides) | ❓ |
| Sony: embedded JPEG covers show; `cover.jpg` too | embedded yes (older Walkmans); `cover.jpg` unknown | ❓ |
| Sony: a card formatted on a Mac works | unknown; Sony says to format it on the Walkman | ❓ |
| Sony: new songs show without Update database | yes (Sony) | ❓ |
| Shanling: relative `.m3u` at the top of the card imports; which steps | yes on an M6 (owner); others unknown | ❓ |
| Shanling: embedded covers show; `cover.jpg` too | embedded yes (review); `cover.jpg` unknown | ❓ |
| Shanling: Apple Lossless plays | probably; treated as unplayable until seen | ❓ |
| Shanling: Library Update wording on models newer than the M6 | same (M3 Ultra review) | ❓ |
| iBasso: `.m3u` at the top of the card with `Music/…` paths imports, with Scan M3U Playlist on | yes (manual, for `.m3u`; paths not stated) | ❓ |
| iBasso: an imported playlist lists each song once, and a second scan doesn't add them again | unknown; a DX180 review saw relative paths list songs twice. If so, try the form the player exports, or absolute paths | ❓ |
| iBasso: embedded covers show; `cover.jpg` too | embedded yes (DX320 review); owners disagree on `cover.jpg` | ❓ |
| iBasso: Scan M3U Playlist and the short-song skips are off at first | off in the pictures (DX180, DX260, DX270 and DX340 manuals) | ❓ |
| iBasso: Scan M3U Playlist is there on the DX170, DX240, DX300, DX300 MAX, DX320 and DX320 MAX | unknown (their manuals show Media Scan, not its switches) | ❓ |
| iBasso: how a DX160 or DX220 imports `.m3u` | unknown (Scanning has no switch for it) | ❓ |
| iBasso: a DX270 shows new songs after a sync without Media Scan | no (it restores the card's last scan) | ❓ |
| Astell & Kern: new songs show without Initialize Media Scan | unknown (owners say inserting the card scans it) | ❓ |
| Astell & Kern: Initialize Media Scan keeps playlists made on the player | unknown | ❓ |
| Astell & Kern: an `.m3u` in `Playlist` or `playlists` on the card shows under Playlist; which paths work | unknown (playlists off); owners disagree | ❓ |
| Astell & Kern: embedded covers show, WAV and AIFF included; `cover.jpg` too | yes, but not in WAV and AIFF (bliss) | ❓ |
| Astell & Kern: an exFAT card works | unknown (the manuals recommend FAT32) | ❓ |
| Astell & Kern: the scan menu is the same on a full Android model, and an SP3000 updated to one | yes (PD5, PD20, SP4000 and SP4000T manuals); updated SP3000 unknown | ❓ |
| Cayin: Apple Lossless and AIFF play in Cayin Music on the models named | yes (Cayin's N7 table; their guides say only "all popular") | ❓ |
| Cayin: embedded covers show; `cover.jpg` too | unknown (the guides show covers, not their source) | ❓ |
| Cayin: new songs show only after Music scanning; its 60-second and 500 KB filters are on at first | yes (guides); filters from an owner | ❓ |
| Cayin: an `.m3u` at the top of the card loads in Cayin Music or HiBy Music; which paths work | unknown (playlists off) | ❓ |
| Cayin: the N3Ultra's "USB Storage" mode shows the card on a Mac as a drive | unknown (the guide doesn't say) | ❓ |
| Innioasis G3: a relative `.m3u` in `Playlists` imports with Import playlist, songs and all | unknown (the manual says paths must match, not how) | ❓ |
| Innioasis G3: embedded covers show with Album cover display on; `cover.jpg` too | unknown (the manual has the setting, not the source) | ❓ |
| Innioasis G3: Apple Lossless or AIFF plays | unknown (not in the manual's list; converted) | ❓ |
| Innioasis G3: new songs show only after Music scan › Scan all | yes (manual) | ❓ |
| Innioasis G3: photos in `Pictures/<album>/` show in Gallery, one album per folder (#187) | unknown (the manual has the Gallery and albums, not that folders are albums) | ❓ |
| Innioasis G3: the screen is 480 × 800, so 960 × 1600 copies look sharp and open quickly (#187) | unknown (a retailer's G1 listing; Innioasis gives no pixels) | ❓ |
| Other: AGPTEK T08X takes only a FAT32 card | yes (AGPTEK's FAQ) | ❓ |
| Other: relative `.m3u` in `Playlists` imports | depends on the music app | ❓ |
| `._` files show as songs | unknown (QueueSync removes them) | ❓ |

## 27. Rockbox on the iPod classic and iPod mini (#155)

Defined from Rockbox's source and manual (research in
[research/ROCKBOX_IPOD_CLASSIC_MINI.md](research/ROCKBOX_IPOD_CLASSIC_MINI.md)),
like the iPod 5th generation (§14). The mini was checked on 2026-12-11 (a
flash-modded mini, 256 GB, on Rockbox); the classic is still for an owner.
With Rockbox's USB screen up:

| Check | Expected (Rockbox source) | Seen |
|---|---|---|
| Classic: USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | `05ac:1261`, `Rockbox.org`, `Rockbox media player` | ❓ |
| Mini (1G or 2G): the same | `05ac:1205` on both, `Rockbox.org`, `Rockbox media player` | ✅ Mini: `05ac:1205`, `Rockbox.org`, `Rockbox media player`, 480 Mb/s |
| Disk vendor and model (`ioreg -r -c IOMedia -l`) | the drive's (or flash or CompactFlash mod's) ATA name | ✅ Mini (flash mod): `Adapter 3rd Gen` (`diskutil info`), 512-byte blocks, removable |
| `diskutil list`: scheme, partitions | Master Boot Record; Apple's firmware partition hidden, one FAT32 volume (taken from the Video; a big flash mod may be GPT) | ✅ Mini (256 GB flash): Master Boot Record; only the FAT32 volume listed, as the second partition, 41 MB in (Apple's partition before it) |
| No "Card Format" warning in setup or on the device page | none (`keepsFirmwarePartition`) | ✅ Mini: none |
| In Apple's disk mode (Classic: Select + Play at start) | not recognised as the Rockbox iPod; the USB product ID is the same as Rockbox's (unconfirmed); a set-up iPod still known by its volume | ✅ Mini: shown as "Connected", not "Connected by USB"; known by its volume, no setup window. USB IDs not read |
| Classic: the bootloader's own USB mode (Select + Right at start) | recognised like Rockbox's USB screen | ❓ |
| Mini: covers in Now Playing on the standard theme | a 110 px `cover.jpg`, shown at 55 × 55 in grey | ✅ shown on cabbiev2 |

Then a full sync as in §14: music in Files and Database, a playlist from
`/Playlists`, covers in Now Playing, Automatic Resume in an audiobook,
`iPod_Control` untouched, eject and leaving USB mode. ✅ Mini: Rockbox
already chosen in the setup window (#181); a small sync (6 songs, a playlist,
10 covers, an audiobook, a podcast episode) without errors; music in Files
and Database after Initialize Now; the playlist plays from Files ›
Playlists; the audiobook resumed where it stopped with Automatic Resume on;
after Eject the disk left the Mac and reconnecting asked nothing. The mini
stayed on its USB screen until unplugged: its USB keypad mode (the wheel
changes the Mac's volume) keeps it connected. Not checked: whether
`iPod_Control` was left untouched, playing the podcast episode. Classic: ❓

## 28. Fosi Audio DAP Neo on stock (#32)

Defined from Fosi's support page (guide, FAQ, firmware notes to V1.6.2),
its Music Sorting Tool and DAP Neo CE's study of stock V1.3.7
([research/FOSI_DAP_NEO.md](research/FOSI_DAP_NEO.md)). No one on the
project has one; an owner's report with proof outweighs these. With **USB
Data Copy** chosen:

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | `071b:3203`? (CE, "still need verification"); SCSI name "Fosi Audio DSP Neo" | ❓ |
| Drives on the Mac and their names | two: `DAP Sys` and the card (named by its volume label) | ❓ |
| A card formatted by the player (Format TF Card); exFAT card | FAT32; exFAT not documented, so QueueSync warns | ❓ |
| A FLAC made by **Convert songs the DAP Neo can't play** plays | yes, if AudioToolbox's blocks are ≤ 4,608 samples (Fosi's tool re-encodes larger ones); read max blocksize with `metaflac --show-max-blocksize` | ❓ |
| Apple Lossless `.m4a`, AIFF | skipped (not in Fosi's list) | ❓ |
| Track order in **Folders** with "01 Title" names | in order (plain character sort, so zero-padded numbers matter) | ❓ |
| Covers inside AAC, MP3 and FLAC; a 500 px cover; very large art | shown; size limit unknown | ❓ |
| `.queuesync` and `._*` files in **Folders**; do `._*` files upset the library | unknown | ❓ |
| Library after eject: updates by itself? | yes (Fosi); else Update Media Library | ❓ |
| Breakpoint set to Position: a place kept per file? | not documented; audiobooks off until it is | ❓ |

## 29. Sony Walkmans before Android on stock: NW-A30, A40, A50, ZX300, WM1A/WM1Z (#39, #76)

Defined from Sony's Help Guides for all five series, read in full
([research/SONY_WALKMAN.md](research/SONY_WALKMAN.md),
[research/SONY_ZX300_A30.md](research/SONY_ZX300_A30.md)). No one on the
project has one; an owner's report with proof outweighs these. With the
card in before connecting:

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product in storage mode (`system_profiler SPUSBHostDataType`), per model | vendor `054c`; product unknown (`0b8c` is the A45 in USB DAC mode) | ❓ |
| Mass storage on connect, no menu step | yes (every guide) | ❓ |
| Drives on the Mac and their names | two: `WALKMAN` (built-in) and the card; the card named `SD_CARD` after a format on the Walkman? | ❓ |
| Setup window: which drive is which | WALKMAN → Built-in by name, the other → Card | ❓ |
| Card formatted by the Walkman (Format SD Card): FAT32 or exFAT; built-in memory | unknown; QueueSync accepts both | ❓ |
| Apple Lossless `.m4a`, AIFF, FLAC, WAV, AAC, MP3 in `MUSIC` play | yes (every guide) | ❓ |
| Track order in an album: tag track number or file name | unknown | ❓ |
| Covers inside AAC, MP3, FLAC; a 600 px cover | shown (Sony: JPEG only, not every format) | ❓ |
| Library after unplugging: new songs appear by themselves? | not documented; else Rebuild Database | ❓ |
| `.queuesync` and `._*` files: shown as tracks or folders? | unknown | ❓ |
| QueueSync's `.m3u` (UTF-8, no BOM, `#EXTINF`) directly in `MUSIC` shows under Playlists, and its songs (paths from `MUSIC`) play, on each drive | yes (a WM1A owner, without `../`); untested, the Music tab says so (#206) | ❓ |
| Those playlists show without Rebuild Database | unknown | ❓ |
| Song names with accents in those playlists | flaky in the WM1A owner's report | ❓ |
| An `.m3u8` is read too | unknown (not confirmed anywhere) | ❓ |
| Audiobook `.m4b` or long MP3: place kept per file? | not documented; audiobooks off until it is | ❓ |
| The same album chosen for both drives | shows twice (Sony) | ❓ |

## 30. Sony Walkman E390 series on stock: NW-E393, E394, E395, E393L, E394L (#78)

Defined from Sony's Help Guides for the E390 and E390L, read in full
([research/SONY_NW_E39X.md](research/SONY_NW_E39X.md)). No one on the
project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | vendor `054c`; product unknown | ❓ |
| Mass storage or MTP on connect; any mode step (the L models' "file transfer mode") | the Finder shows `WALKMAN` (guide); no mode named | ❓ |
| Drive name, file system after Format on the Walkman | `WALKMAN`; FAT32 or exFAT not stated; QueueSync accepts both | ❓ |
| Setup window: one drive, called the Walkman, no Card Format warning | yes | ❓ |
| MP3, AAC `.m4a`, WAV 44.1 kHz/16-bit in `MUSIC` play | yes (guide) | ❓ |
| A 48 kHz WAV; a 48 kHz AAC | WAV unplayable (guide); QueueSync converts both down to 44.1 kHz | ❓ |
| Track order under **Album** with tag track numbers; under **Folder** with "01 Title" names | Album: unknown; Folder: name order (guide) | ❓ |
| Covers inside AAC and MP3 copied by QueueSync; a 500 px cover | "may not" show for Finder copies (guide) | ❓ |
| Library after unplugging: new songs appear by themselves | yes, after building its database (guide) | ❓ |
| `.queuesync` and `._*` files: shown under Folder, or as unplayable songs? | unknown | ❓ |
| An `.m3u` in `MUSIC` with paths relative to `MUSIC` shows under Playlists | unknown (only an older NWZ-E384 report) | ❓ |
| The NW-WS413/WS414 (no screen) behave the same | same Finder, folder and format rules (guide); left out of the definition | ❓ |

## 31. Cowon Plenue D2 on stock (#43)

Defined from Cowon's manual (mirrored text; Cowon's own sites are gone),
owners' reports and reviews
([research/COWON_PLENUE_D2.md](research/COWON_PLENUE_D2.md)). No one on
the project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | vendor `0e21` (Cowon); product unknown (the D3 is `0a12`) | ❓ |
| Drives on the Mac and their names; one USB device for both | two: built-in memory and the card; names unknown | ❓ |
| Setup window asks which drive is which; both set up as one player | yes (no hints to tell them apart) | ❓ |
| Built-in memory's file system; an exFAT card | FAT32 expected; exFAT "not recognised" (an owner) | ❓ |
| AAC `.m4a` plays | not in Cowon's list; a review, an owner and a retailer say yes; QueueSync copies it (untested note in the app) | ❓ |
| Apple Lossless `.m4a`, AIFF, FLAC made by **Convert songs** play | yes (manual) | ❓ |
| Covers inside MP3, ALAC and FLAC copies; a 500 px cover | shown (owners) | ❓ |
| A `cover.jpg` in the album folder | owners disagree; not written | ❓ |
| Library after eject: new songs appear by themselves, or need Database update | unknown | ❓ |
| `.queuesync` and `._*` files in the Browser; do `._*` files upset the database | unknown | ❓ |
| An `.m3u` with relative backslash paths in a `Playlists` folder | Cowon: songs must be in the playlist's own folder; playlists off | ❓ |
| The same album chosen for both drives | shows twice | ❓ |

## 32. SanDisk Clip Sport Plus, Clip Sport and Clip Jam on stock (#80)

Defined from SanDisk's manuals (the Jam's only in part), support pages and
owners' reports on SanDisk's forum
([research/SANDISK_CLIP_STOCK.md](research/SANDISK_CLIP_STOCK.md)). No one
on the project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | vendor `0781`; Sport Plus `d001`? (a snippet); Sport and Jam unknown | ❓ |
| Drive names; the Sport Plus mounts without a partition-table fix | `SPORT PLUS`; `CLIP SPORT` or `CLIP JAM` plus the card's own name | ❓ |
| Setup window picks the built-in drive by its name; the card as Card | yes | ❓ |
| File system of the built-in memory after Format; a card over 32 GB | FAT32; cards up to 32 GB (SanDisk) | ❓ |
| AAC `.m4a` songs; an AAC song over 15 minutes (Sport Plus), over 17 (Sport) | play; long ones may be skipped | ❓ |
| FLAC made by **Convert songs**: 16-bit on the Sport Plus; FLAC on the Sport | plays | ❓ |
| WAV on the Sport Plus; WAV and FLAC on the Jam | Sport Plus yes (KB); Jam not in its manual | ❓ |
| Covers inside the songs at 400 px; on the card as well as built in | shown; an owner saw card art fail on an older Clip | ❓ |
| Sport Plus: an `.m4b` book and an MP3 book in `Audiobooks` show under Books and keep their place (`.pos`) | yes for files SanDisk names (.mp3); `.m4b` unknown | ❓ |
| Sport Plus and Sport: episodes in `Podcasts/<show>` keep their place; how shows are grouped | yes (`.pos`); grouping unknown | ❓ |
| Sport: a non-Audible book in `Audiobooks` under Books | manual says Audible only; audiobooks off | ❓ |
| Jam: does a podcast keep its place | owners say no; podcasts off | ❓ |
| Library after unplugging: new songs appear; the Sport's card asks **Build database?** | not documented / yes (manual) | ❓ |
| `.queuesync` and `._*` files in Folders, or as unplayable songs | unknown (older Clips listed `._*` as songs) | ❓ |

## 33. Lotoo PAW 6000, PAW GT2 family and PAW Pico on stock (#42)

Defined from Lotoo's manuals (ManualsLib copies; Lotoo's own site didn't
answer), Phile Web's firmware notes and reviews
([research/LOTOO_PAW.md](research/LOTOO_PAW.md),
[research/LOTOO_PAW_GOLD_TOUCH.md](research/LOTOO_PAW_GOLD_TOUCH.md)). No
one on the project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`), in Storage mode | unknown for every model | ❓ |
| 6000 and GT2: choosing **Storage** on connect shows the card as one drive; its name | yes (manuals); the card's own name | ❓ |
| Pico: one drive named `PAWPICO`, set up by its name | yes (manual) | ❓ |
| Card file system: FAT32 and exFAT; a card the player formatted | both expected; the 6000 and GT2 manuals name neither | ❓ |
| 6000 and GT2: Apple Lossless `.m4a` and AIFF | not in Lotoo's lists; QueueSync skips or converts them | ❓ |
| Pico: Apple Lossless and AIFF play | yes (manual) | ❓ |
| Covers inside the songs at 500 px; a `cover.jpg` in the album folder | shown (manual); `cover.jpg` unknown, not written | ❓ |
| Library after unplugging: new songs appear, or need a database update or the card reinserted | Lotoo: update the database | ❓ |
| An `.m3u` with relative paths: does it load, and where does it show | one owner: Folders only; playlists off | ❓ |
| `.queuesync` and `._*` files in Folders, or as unplayable songs | unknown | ❓ |
| Mjolnir: songs on a drive in its USB-A port show in the same library | unknown | ❓ |

## 34. Shokz OpenSwim Pro on stock (#140)

Defined from Shokz's manual (the Japanese PDF) and Shokz's own guides
([research/SWIM_PLAYERS.md](research/SWIM_PLAYERS.md)). No one on the
project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | unknown | ❓ |
| One drive named `SWIM PRO`, set up by its name | yes (Shokz) | ❓ |
| File system and partition map (`diskutil info`) | unknown; FAT32 or exFAT expected | ❓ |
| **Play order:** songs copied out of name order, and two albums; what plays first | Shokz: may not follow file names; older OpenSwim: by when each copy finished | ❓ |
| Does deleting or replacing songs change the order of the others; how macOS reuses freed folder slots | unknown | ❓ |
| Folders: subfolders (Artist/Album) play; Volume ± held skips to the next folder; which folders count | Shokz: folder skipping after a firmware update; depth unknown | ❓ |
| AAC `.m4a`, 24-bit 96 kHz FLAC, and Apple Lossless `.m4a` (should be skipped) | AAC and FLAC play (manual); ALAC not listed | ❓ |
| An `.m4b` audiobook plays; a long book or episode keeps its place after switching off | `.m4b` not listed; no place kept described | ❓ |
| `.queuesync` and `._*` files played as songs, or files the player makes | unknown | ❓ |
| A pause after unplugging while it "organizes files" | older OpenSwim: yes; Pro unknown | ❓ |

## 35. HumanWare Victor Reader Stream 3 on stock (#141)

Defined from HumanWare's Stream 3 user guide v1.7, its FAQ and support
page, and the Stream 2 guide for playlists
([research/VICTOR_READER_STREAM.md](research/VICTOR_READER_STREAM.md)). No
one on the project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| Plugged in by USB-C: MTP only, or a mounted drive too (`system_profiler SPUSBHostDataType`, USB IDs) | MTP (HumanWare) | ❓ |
| Card file system, partition map and volume name of a card the Stream 3 has used (`diskutil info`) | exFAT works without formatting (FAQ); rest unknown | ❓ |
| Music in `$VRMusic/Artist/Album` shows as the All Music book, folder levels as expected | yes (guide) | ❓ |
| Play order: "01"…"10" track names, and albums, in alphabetical order | alphabetical (guide) | ❓ |
| AAC `.m4a`, FLAC, WAV play; Apple Lossless `.m4a` (should be skipped) | AAC, FLAC, WAV listed; ALAC not | ❓ |
| A QueueSync `.m3u` (relative paths, `#EXTINF`, UTF-8) at the top of `$VRMusic` shows as a music book and plays in order | format not named for the Stream 3; M3U on the Stream 2 | ❓ |
| An audiobook folder in `$VROtherBooks` is one book and keeps its place; an `.m4b` plays, with or without chapters | one book per folder, place kept (guide); chapters unknown | ❓ |
| Podcast folders in `$VRPodcasts`: each episode a book with its place; episodes sorted by their date prefix | yes (guide) | ❓ |
| `.queuesync` and `._*` files ignored, not read out as books or songs | unknown | ❓ |
| Where bookmarks live: do they survive QueueSync replacing a book's files | unknown | ❓ |

## 36. Mechen M30 on stock (#38)

Defined from Mechen's M30 user guide with its FAQ and the shorter manual
(ManualsLib copies; [research/MECHEN_M30.md](research/MECHEN_M30.md)). No
one on the project has one; an owner's report with proof outweighs these.

| Check | Expected | Seen |
|---|---|---|
| USB IDs, manufacturer, product (`system_profiler SPUSBHostDataType`) | unknown | ❓ |
| One drive, the card; its volume name, file system and partition map (`diskutil info`) | card only (manual); rest unknown | ❓ |
| A 64–256 GB card formatted exFAT on a Mac reads; what **Format device** writes | unknown | ❓ |
| Files in an album play by name ("01"…"12") | by name, ASCII order (manual) | ❓ |
| **Folder order:** two albums copied out of name order; which shows first in Folder view | the order copied (manual) | ❓ |
| AAC `.m4a` plays in mono; Apple Lossless `.m4a` and AIFF play or are skipped | AAC mono (manual); ALAC not listed; AIFF listed | ❓ |
| A 640 px JPEG cover inside a song shows; a song with lyrics shows lyrics | yes (manual) | ❓ |
| An audiobook in `Audiobooks` plays from Folder view; after switching off, it resumes in that file, and in each book or only the last | resumes (FAQ 33); per book unknown | ❓ |
| How the library updates after USB; what Settings › Update playlist does | unknown | ❓ |
| `.queuesync` and `._*` files shown as folders or played as songs | unknown | ❓ |
| Micro-USB and USB-C units: same behaviour and firmware | unknown | ❓ |
