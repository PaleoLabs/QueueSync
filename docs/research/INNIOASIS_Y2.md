# Innioasis Y2 (stock firmware): research notes

Checked 2026-12-02 for #31. No one on the project has a Y2, so every fact
here is 🔶 until a device check. Innioasis publishes almost nothing
Y2-specific; most facts come from the community's stock-ROM release notes
and a decompile of the stock launcher. The definition is minimal, like the
Y1's (decided with Brian): music and audiobooks only, **the card only**.
Built-in memory is #58.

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
- Whether it asks to "Turn on USB storage" like the Y1: unknown. The
  connect steps say "if it asks, confirm it".
- **Two drives:** 64 GB built in (`/storage/sdcard0`) and a microSD slot
  (`/storage/sdcard1`, cards up to 2 TB). Whether both show as separate
  disks on a Mac, and their disk names: unknown. So the first definition
  uses the card only and the connect steps tell the user to choose it.
- **USB identity: unknown.** As on the Y1, a MediaTek vendor ID alone
  would match many devices: no signature, chosen in the setup window.
- **File system: unknown.** FAT32 and exFAT allowed, as on the Y1.
- The card is removable: card-reader note included.

## Music

- Formats: the Y2 manual (only seen as a search summary; manuals.plus
  refuses automated reads) lists MP3, AAC, FLAC, APE, WAV, WMA, OGG, M4A
  and more; a review lists MP3, WAV, FLAC, APE, OGG. Neither is
  confirmed, so it's MP3, AAC (M4A) and FLAC like the Y1, whose music app
  it shares (FLAC is in both lists too; #129). WAV is the likeliest to add
  after a check.
- Music folder name: unknown (Android scans the whole card).

## Audiobooks and podcasts

- The launcher treats a file as a book if its path is under
  `/storage/sdcard0/Audiobooks` or `/storage/sdcard1/Audiobooks` (also
  lowercase), so `Audiobooks` on the card works. Books keep their own
  place and speed, separate from music.
- `.m4b`: unknown.
- Podcasts: no podcast section, no podcast strings in the launcher. Off,
  with a reason in the app.

## Unknown or off

- **Playlists:** Import/Export M3U since 3.1.7. Export writes `#EXTM3U`
  and absolute `/storage/sdcard0/...` paths, UTF-8, `\n`, `.m3u`;
  export folder unknown. Import asks for a `.m3u` under `/storage` and
  seems to match songs by file name only. Off until checked: matching by
  file name could pick the wrong song.
- **Covers:** embedded art only (`MediaMetadataRetriever`); no
  `cover.jpg`/`folder.jpg` in the launcher. So `albumCovers` has
  `style: embedded` (#111, docs/PLAYERS.md §5.1.1): the cover goes inside
  each song's copy. 480 px, as the Y1 (its screen isn't documented); to
  check on a device (🔶).
- **Photos:** not documented: off.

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

## Sources

- Community stock ROM releases: https://github.com/y1-community/y1-stock-rom/releases
- Stock launcher decompile: https://github.com/y1-community/myLauncher
- https://github.com/SchulzCode/Y2Player
- Review: https://www.hifioasis.com/?p=13949
- Innioasis Y1 docs (same music app):
  https://www.innioasis.com/a/docs/general-usage/content
- The manuals.plus manual (https://manuals.plus/asin/B0GZZVT982) refused
  automated reads.

## Why the definition says what it does

Field names are the JSON's (`innioasis.y2` in `BuiltInPlayers.json`).

- **`recognition.usbSignatures`** none: USB IDs and names aren't
  published; chosen in the setup window.
- **`recognition.connectSteps`:** "confirm USB storage if asked" (the
  Y1 asks; unknown on the Y2), and "QueueSync uses the card" because the
  Mac may show two drives.
- **`storage.mountPath` `/storage/sdcard1`:** the card's path on the
  player (from the launcher). Not used yet: no playlists.
- **`storage.drives`** none: card only until the disk names are known
  (#58).
- **`storage.fileSystems`:** UNVERIFIED, as on the Y1.
- **`baseFeatures.music`:** MP3 and AAC, the Y1 music app's documented
  formats; the Y2's own list isn't confirmed.
- **`audiobooks`:** `Audiobooks`, where the launcher keeps your place.
- **Reserved root folders:** see Reserved above.
