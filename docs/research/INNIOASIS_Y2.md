# Innioasis Y2 (stock firmware): research notes

Checked 2026-12-02 for #31. No one on the project has a Y2, so every fact
here is 🔶 until a device check. On 2026-12-02 Innioasis seemed to publish
almost nothing Y2-specific, so most facts came from the community's
stock-ROM release notes and a decompile of the stock launcher. By
2026-12-07 Innioasis had a Y2 docs set, but it is the Y1's text (see
Maker's documents). The definition is minimal, like the
Y1's (decided by the maintainer): music and audiobooks only, at first on
**the card only**. The built-in memory was added as a second drive on
2026-12-15 (#58).

## Firmware

- Stock: Android 4.4 (4.4.2 / 4.4.4) on a MediaTek MT6582
  (`MT6582_Android_scatter.txt`), not the Y1's 4.2 on MT6572. CS43131 DAC.
- Versions: 3.1.7 at launch, 3.2.4 on retail units, 3.2.8 latest
  (2026-11-27; its launcher reports 3.2.9).
- The stock launcher's package is still `com.innioasis.y1`: the Y2 runs
  the Y1's music app, so the Y1 docs on formats and Audiobooks apply.

## Connecting

- USB mass storage, not MTP: the stock boot image's `default.prop` has
  `persist.sys.usb.config=mass_storage`.
- Innioasis's Y2 pages (2026-12-07): "Your Innioasis Y2 uses USB storage
  mode, not MTP"; short-press the center button and confirm "Turn on USB
  storage". The connect steps now say so (they used to say "if it asks").
- **Two drives:** built-in memory (`/storage/sdcard0`) and a microSD slot
  (`/storage/sdcard1`, cards up to 2 TB). Built in is **8 GB**, not 64:
  Innioasis's spec page says 8 GB ROM, its shop offers "8GB or 72GB", and
  the Amazon listing says it "Comes with a 64GB microSD card". (The
  2026-12-02 note had 64 GB built in.) Whether both show as separate
  disks on a Mac, and their disk names: unknown. The first definition
  used the card only. Since #58 both are drives with no recognition
  hints, as on the Cowon Plenue D2: setup asks "Which drive is this?"
  once. The launcher reads `Audiobooks` on both volumes (see
  Audiobooks), so books keep your place on either. How much of the 8 GB
  Android leaves free: unknown.
- **USB identity: unknown.** As on the Y1, a MediaTek vendor ID alone
  would match many devices: no signature, chosen in the setup window.
- **File system: unknown.** FAT32 and exFAT allowed, as on the Y1.
- The card is removable: card-reader note included.

## Music

- Formats (Innioasis, read 2026-12-07): the spec page lists MP3, WAV,
  FLAC, APE, OGG, M4A, AAC, WMA, MP2, AMR, MID, M4R, MMF, WV, AIF, AU,
  RA, MKA, AC3, CAF, 3GPP, DFF; the product page says 21 formats; the
  Amazon listing agrees. **ALAC isn't named** (M4A can hold either AAC
  or ALAC). The music app page reads tags from MP3, M4A, FLAC, OGG, M4R
  and APE only.
- So MP3, AAC (M4A) and FLAC are on (#129). WAV and AIFF play, but show
  no titles, so they stay off (the maintainer, 2026-12-07) and become FLAC when
  Convert is on. ALAC stays off until checked.
- Music folder name: unknown (Android scans the whole card).

## Audiobooks and podcasts

- The launcher treats a file as a book if its path is under
  `/storage/sdcard0/Audiobooks` or `/storage/sdcard1/Audiobooks` (also
  lowercase), so `Audiobooks` on the card works. Books keep their own
  place and speed, separate from music.
- `.m4b`: unknown.
- Podcasts: no podcast section, no podcast strings in the launcher. Off,
  with a reason in the app.
- Innioasis's Y2 Audiobook App FAQ (read 2026-12-12): "The resume
  playback function only applies to audiobooks and podcasts stored in the
  "Audiobooks" folder on the device." So podcasts sync there, one folder
  per show (#184, decided 2026-12-12).

## Unknown or off

- **Playlists:** Import/Export M3U since 3.1.7. Export writes `#EXTM3U`
  and absolute `/storage/sdcard0/...` paths, UTF-8, `\n`, `.m3u`;
  export folder unknown. Import asks for a `.m3u` under `/storage` and
  seems to match songs by file name only. Off until checked: matching by
  file name could pick the wrong song.
- **Covers:** embedded art only (`MediaMetadataRetriever`); no
  `cover.jpg`/`folder.jpg` in the launcher. This comes from the community
  decompile only: no Innioasis document mentions album art (2026-12-07),
  so the definition's fact is `userReports` (it said `documented`). So `albumCovers` has
  `style: embedded` (#111, docs/PLAYERS.md §5.1.1): the cover goes inside
  each song's copy. 480 px, as the Y1 (its screen isn't documented); to
  check on a device (🔶).
- **Photos:** Innioasis's Y2 Photo App page (read 2026-12-12): ".PNG and
  .JPG", folder and file windows; 480 × 360 screen (HiFi Oasis). In
  `Photos` at 960 × 720 (#185, decided 2026-12-12).

## Reserved

Android's folders (as on the Y1), recordings, `Playlists` (the export
folder may be there), `Themes` (the stock launcher's themes, on built-in
memory but reserved on the card too), and `Y2Player` (the community
launcher's own folder). The Y1's `.rockbox` and `better-Y` are left out:
no Y2 port of either.

## Community software

- `SchulzCode/Y2Player`: a replacement launcher, not stock. Its paths
  confirm the volumes (internal `/storage/sdcard0`, `/mnt/sdcard`; card
  `/storage/sdcard1`, `/mnt/sdcard2`, `/mnt/extSdCard`); it skips hidden
  folders, `Android` and `LOST.DIR`; its own playlists go to
  `Y2Player/Playlists/*.m3u8`, relative paths. Not defined.

## Maker's documents (read 2026-12-07)

Innioasis has no Y2 manual PDF online. Read: the Y2 docs
(https://www.innioasis.com/a/docs/docs-category/y2, 21 pages), the
product page (https://www.innioasis.com/products/y2) and the Amazon
listing (https://www.amazon.com/dp/B0GZZVT982; no "User Guide" PDF in it).
The printed manual on manuals.plus still refuses automated reads (403):
**not read**.

The Y2 docs are the Y1's: every page shared by name is word for word the
same apart from the menu. The spec page (battery 1300 mAh, 8 GB ROM)
matches the Y2's product page, so it is the Y2's, filed under both. The
"Transfer files to your player" page is the **G1**'s (MTP), not the Y2's.
The shop pages mix Y1 and Y2 text ("Y1 pairs quickly…" on the Y2 page;
Bluetooth 4.2 and 5.3 both).

- **USB:** USB storage mode, not MTP; confirm "Turn on USB storage".
  Connect steps updated.
- **Formats:** see Music. No ALAC; FLAC-first (#129) stands.
- **Covers:** nothing, either way. Embedded covers (#111) rest on the
  launcher decompile alone.
- **Storage:** 8 GB built in, microSD slot, a 64 GB card in the box
  (Amazon), cards "up to 2TB" (Amazon). Built-in memory: a drive since
  #58.
- **Playlists:** M3U import and export (docs, product page, Amazon); no
  folder, path style or encoding. Still off.
- **Audiobooks:** only the `Audiobooks` folder. Amazon lists M4B among
  audiobook formats; the docs say encrypted `.m4b`/`.aax` aren't read.
  Plain `.m4b` still unknown.
- **Podcasts:** not mentioned; "no podcast section" is from the
  decompile, so the definition's fact is `userReports` (it said
  `documented`).
- **Gaps:** USB identity, disk names, file system, library refresh,
  playlist folder and paths, covers. None is in any Innioasis document.

## Sources

- Innioasis Y2 docs, product page and Amazon listing, read 2026-12-07:
  see Maker's documents.
- Community stock ROM releases: https://github.com/y1-community/y1-stock-rom/releases
- Stock launcher decompile: https://github.com/y1-community/myLauncher
- https://github.com/SchulzCode/Y2Player
- Review: https://www.hifioasis.com/?p=13949
- Innioasis Y1 docs (same music app):
  https://www.innioasis.com/a/docs/general-usage/content
- The manuals.plus manual (https://manuals.plus/asin/B0GZZVT982) refused
  automated reads (again 2026-12-07).

## Why the definition says what it does

Field names are the JSON's (`innioasis.y2` in `BuiltInPlayers.json`).

- **`recognition.usbSignatures`** none: USB IDs and names aren't
  published; chosen in the setup window.
- **`recognition.connectSteps`:** press the center button to confirm
  "Turn on USB storage" (Innioasis's Y2 pages), and "QueueSync can sync
  to both" because the Mac may show two drives.
- **`storage.mountPath` `/storage/sdcard1`:** the card's path on the
  player (from the launcher). Not used yet: no playlists.
- **`storage.drives`:** Built-in (`/storage/sdcard0`) and Card
  (`/storage/sdcard1`), paths from the launcher and `Y2Player`; no
  recognition hints, as no disk names are known, so setup asks which is
  which (#58, copies the Plenue D2).
- **`storage.fileSystems`:** UNVERIFIED, as on the Y1.
- **`baseFeatures.music`:** MP3, AAC and FLAC (#129), formats on
  Innioasis's spec page whose tags the music app reads. ALAC isn't named.
  WAV and AIFF play without titles, so they stay off (the maintainer, 2026-12-07)
  and are converted to FLAC when Convert is on.
- **`audiobooks`:** `Audiobooks`, where the launcher keeps your place.
- **`podcasts`:** `Audiobooks` too (#184), the only folder where the Y2
  keeps your place; `SharedSpokenFolder` keeps book and show folders
  apart.
- **`photos`:** `Photos`, 480 × 360 screen, 960 × 720 copies (#185).
- **Reserved root folders:** see Reserved above.
