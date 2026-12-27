# Shanling Q2: research notes

Why the Shanling Q2's entry in `QueueSync/Core/Players/BuiltInPlayers.json`
says what it does. Moved here from the Swift definition when the built-in
players became a JSON catalog (#55); JSON can't hold comments. Field names
are the JSON's.

## Sources

Checked 2026-11-15; USB identity 2026-11-21.

- Shanling Q2 Quick Start Guide v1.0 (stock firmware), spec page and V1.36
  firmware notes; all read again 2026-12-07 (see below).
- Q2 Pod README, docs/internals.md, docs/discovery.md and the Q2 Pod User
  Guide for release 1.8.5 (https://github.com/DiamondBond/q2-pod), which is
  GPL-3.0 licensed. We use facts from its documentation, not code.
- A Q2 on stock V1.36, read over USB.
- A Q2 on stock firmware, checked on the device 2026-12-02 (songs,
  playlists, covers, USB, firmware install). Still open: track order,
  accented names, the playlist import menu path, where stock shows its
  version, and whether `Audiobooks/` / `Podcasts/` files show up among its
  songs.

## Maker's documents (read 2026-12-07)

All from Shanling's Q2 download page (https://en.shanling.com/download/150)
and product page (https://en.shanling.com/product/500).

- **Quick Start Guide v1.0: confirmed, and read.** The page's *Manual*
  link (http://openwin.shanling.com:9000/pdf/sms/Q2v1.0.pdf, 24 pages,
  English and Chinese) is a text PDF, so it was read as text. It covers:
  - **USB:** swipe down for the quick access menu, set "USB AUDIO / USB
    Storage / USB DAC" to **USB Storage**; the card "will show up as a new
    drive". Matches the connect steps.
  - **Library:** "Local Songs > Update Library", then "Scan music now".
    Matches the library-scan step.
  - **Firmware:** System Setting → System Update → Network Update or **TF
    card update**, the file in the card's root. Matches the menu path.
  - Cards up to 2 TB. Nothing on formats, file systems, partitions,
    playlists or covers.
- **Spec (the last product-page image, `/upload/Q2-17.jpg`):** DSD (iso,
  dsf, dff; no DST), iso, dxd, ape, **flac**, wav, aiff, alf, dts, mp3,
  wma, aac, ogg, **alac**, mp2, m4a, ac3, **m3u, m3u8**, opus. All five
  of Apple's formats, and FLAC. Cards up to 2 TB.
- **V1.36 notes (download page):** removed the library's track number
  limit; added Album Wall, alphabetical sorting inside playlists and wheel
  navigation; the version is under settings "About" (as checked on the
  device). The local update copies **`update.bin`** to the card root,
  while QueueSync's stock file is `update.tar`, which installed on the
  device (2026-12-04). Shanling's zip wasn't opened here.
- **Not in any Shanling document read:** the playlist folder and format,
  covers, NTFS, and the partition scheme (see Storage). Those rest on Q2
  Pod's docs and the device checks.

## Recognition

- **`recognition.usbSignatures`:** the Q2 is a Linux device on an Ingenic
  chip. In USB Storage mode it uses Linux's standard "mass storage
  gadget": USB IDs 0x0525 / 0xa4a5, manufacturer "ingenic", product
  "composite-storage", disk "Linux" / "File-Stor Gadget". Q2 Pod ships
  Shanling's kernel unchanged, so it reports the same, and firmware can't
  be told apart this way. Both the Ingenic maker AND the gadget IDs or disk
  name must match, so neither a random Linux gadget nor a random Ingenic
  device counts on its own. Other Linux players on Ingenic chips may report
  the same, so the user still confirms.

## Storage

- **`fileSystems`:** exFAT and FAT. An earlier note said Shanling also
  lists NTFS; no Shanling document read on 2026-12-07 says so (the quick
  start and spec name no file system).
- **`stateFolderName` `.queuesync`:** as on every player. Q2 Sync used
  `.q2sync`; a card with only that folder isn't synced until it's erased
  (#388).
- **`partitionTableHiddenOverUSB`:** over USB, the Q2's storage gadget shows
  the Mac only the card's volume, as a whole disk.
- **`partitionScheme`:** one volume on Master Boot Record. The note said
  "as Shanling's guide formats cards", but the quick start says nothing
  about formatting, and over USB the Mac can't see the partition table
  (below). Where MBR came from isn't recorded: a gap.
- **`nameRules.maximumBytes` 100:** keeps paths well inside the Q2's Linux
  and FAT limits, with room for the folders above.
- **`reservedFreeBytes` 200 MB:** for the firmware's caches; Q2 Pod's Cover
  Flow alone needs 16 MB to rebuild.
- **`cardOnlyMusicScope` whole card:** the Q2 plays music anywhere on the
  card, so music QueueSync didn't put there is looked for everywhere
  (outside reserved and hidden items).

## Features both firmwares share

- **`music`:** Q2 Pod's own docs use `/mnt/mmc/Music/…` in their examples.
  Both firmwares play every format Apple Music gives (MP3, AAC, ALAC, WAV,
  AIFF), so nothing is skipped. Shanling's spec lists all five, and FLAC,
  which is in `playableFormats` since 2026-12-07 (so Convert can make FLAC).
- **`playlists`:** Q2 Pod's format, from its user guide (release 1.8.5):
  `.m3u` files of UTF-8 text with `/mnt/mmc/Music/…` paths, CRLF as iTunes
  exporters write them, and `#EXT` comment lines (the Q2 accepts comments
  only if they contain "#EXT"). Confirmed on a Q2 running Q2 Pod 1.8.9
  (2026-11-21): 32 playlists, including ones with thousands of songs,
  imported with every song in place.
  - `loading` imported: both firmwares import playlists by hand (Q2 Pod:
    Library → Playlists → Import), so QueueSync can leave the ones already
    imported out of the folder.
  - Stock has the same settings: it shares the card layout with Q2 Pod,
    which keeps stock's playlist folder "as it is". Confirmed on stock
    (2026-12-02): the same playlists import the same way.
- **`albumCovers`:** what the Q2 looks for (Q2 Pod docs/internals.md,
  checked 2026-11-21): the album grid uses `cover.jpg`, then `folder.jpg`,
  then embedded art; Cover Flow tries embedded art, then `cover`/`folder`
  `.jpg`/`.png`. Stock's decoder handles a baseline JPEG cheaply at any
  size, but a large progressive JPEG or PNG can run the player out of
  memory. 1000 px stays under the 1023 px its JPEG decoder handles at full
  scale.

## Reserved items (both firmwares)

The two firmwares' `reservedItems` are the same, so a card works on both.

- `update.tar`, `update.tar.part`, `recovery-update`, `update.bin`: firmware
  update files (stock and Q2 Pod; `update.bin` is the name Shanling's V1.36
  notes give, reserved 2026-12-07).
- `Q2Pod`, `EQ`, `Podcasts`, `Audiobooks`, `Photos`, `Books`, `Videos`:
  Q2 Pod folders that add their own Library rows, or hold settings.
- `battery-log.txt`: Q2 Pod's log, written to the card.
- Windows' folders are in `ReservedItemRules.common`, not here.
- **`reservedAnywhereNames`** `database.ignore`, `database.unignore`:
  Q2 Pod's folder markers that hide or unhide a folder from the library.

## Stock firmware

Listed first: it's what the Q2 ships with.

- **`coverRefresh`** none: checked on stock (2026-12-02), covers show after
  the library scan alone (they load more slowly than on Q2 Pod, as stock
  caches them).
- **`firmwareUpdateMenuPath`:** checked on stock (2026-12-02): installing
  from this menu works.

## Q2 Pod

- **Tags (checked on Q2 Pod, 2026-12-03):** in an ID3v2.2 tag, Q2 Pod reads
  only the frames before `PIC` (the cover). Frames after it are lost: CSNY
  *Greatest Hits* (`TT2,TAL,TYE,PIC,TP1,…`) showed title and album but
  Unknown Artist; Bruce Edwards *Appalachia* (`…,PIC,TAL,TP1,TT2,…`) showed
  the file name, an album called "Songs" and Unknown Artist. Cover size
  doesn't matter (143 KB failed, 2.2 MB with the artist first was fine).
  v2.3/v2.4 tags with `APIC` first read fine, as do `&`, commas and `!` in
  names and `.m4a` files. Frames flagged `0x4000` (TENC, TLEN) read fine.
  Music's **Convert ID3 Tags… → v2.3** fixed CSNY, Bruce Edwards and
  Snake Valley (all confirmed on the Q2).
- **Empty frame (checked on Q2 Pod, 2026-12-03):** a second cause, in any
  tag version. Tesla "Comin' Atcha Live/Truckin'" (v2.3) starts with a
  `WCOM` frame of size **0** (`57 43 4F 4D 00 00 00 00 00 00`); Q2 Pod
  stops reading at it, so the file name and Unknown Artist showed. Music's
  convert to v2.3 or v2.4 keeps the empty frame. **Convert ID3 Tags… →
  None, then → v2.3** rebuilt the tag without it (and without the cover,
  re-added in Get Info) and fixed it.
- Both reported upstream:
  [DiamondBond/q2-pod#685](https://github.com/DiamondBond/q2-pod/issues/685).
  Not checked on stock; the HiBy R1 (Sonix) reads the same files fine.
- **`audiobooks`:** its own Library row, resume and chapters. Q2 Pod never
  plays an `.m4b` of 2 GB (2³¹ bytes) or more, as its source and user guide
  say. Its guide also says a file longer than about 24 hours (at 44.1 or
  48 kHz) may not play; that depends on the file (a 16-hour book has played
  fine), so it's only a warning.
- **`podcasts`:** Library › Podcasts, which resumes and keeps episodes out
  of music lists. Audio only.
- **`photos`:** Photos › All Photos, and one album per folder directly
  inside. The viewer is 375 × 290; copies fit twice that, so they stay sharp
  and open quickly (about 100 KB each). Q2 Pod only shows a photo fitted to
  its screen, and skips a JPEG over 6 MB or 4096 pixels, which these copies
  never reach. Its decoder wants baseline JPEGs. The limits are Q2 Pod's
  `PHOTOS_MAX` (photos per grid) and `ALBUMS_MAX` (album folders listed).
- **`coverRefresh`:** in Q2 Pod 1.4.3 and later (DiamondBond's), the Refresh
  tile at the end of Cover Flow was removed; the Display setting does the
  same, applied the next time Cover Flow opens.
- **`howToGetURL`:** a support page, never the installer or a download. The
  website's placeholder for now.
