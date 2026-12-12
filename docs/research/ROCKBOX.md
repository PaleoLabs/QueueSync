# Rockbox on any player, and "Other Rockbox player": research notes

Why the Rockbox firmware entries, and the "Other Rockbox player" entry
(`rockbox.other`), in `QueueSync/Core/Players/BuiltInPlayers.json` say what
they do. Moved here from the Swift definitions when the built-in players
became a JSON catalog (#55); JSON can't hold comments. Field names are the
JSON's. Model notes: [ROCKBOX_CLIP.md](ROCKBOX_CLIP.md),
[ROCKBOX_IPOD_VIDEO.md](ROCKBOX_IPOD_VIDEO.md),
[ROCKBOX_IPOD_CLASSIC_MINI.md](ROCKBOX_IPOD_CLASSIC_MINI.md),
[ROCKBOX_EROSQ.md](ROCKBOX_EROSQ.md).

## The Rockbox firmware, on every Rockbox player

Every player's `rockbox` firmware entry repeats the same values; only the
player's short name in the steps, the covers note and fact (whether its
screen shows album art) and any extra reserved root folder (an iPod's
`iPod_Control`) differ. `BuiltInPlayerCatalogTests` checks they stay in
step, so change them all together.

- **`features.audiobooks`, `features.podcasts`:** Settings › General
  Settings › Automatic Resume keeps your place per file (the Help page says
  how to turn it on).
- **`instructions.libraryScan`:** the file browser sees new files at once;
  the database (off until set up) needs updating.
- **`reservedItems.reservedRootNames`:** Rockbox's own folder is hidden
  (`.rockbox`), so never touched. Recordings go in `Recordings`.
- **`reservedItems.reservedAnywhereNames`:** `database.ignore` and
  `database.unignore`, Rockbox's database markers (manual 4.2.2).

## Rockbox manual (read 2026-12-07)

The built manual now reads: the iPod Video's, current build
(https://download.rockbox.org/daily/manual/rockbox-ipodvideo.pdf) and
release 4.0 (https://download.rockbox.org/release/4.0/rockbox-ipodvideo-4.0.pdf).
Its settings, database, album art and codec chapters are shared by every
player; codec notes can differ by player.

- **Codecs (appendix B):** MP3, AAC (AAC-HE is off on the iPod Video, for
  speed; Apple Music's AAC is AAC-LC), Apple Lossless, WAV, AIFF, and
  **FLAC** (high-resolution or multichannel FLAC is mixed down to 16-bit
  stereo; very large block sizes don't play). FLAC is in every Rockbox
  player's `playableFormats` since 2026-12-07 (the maintainer's decision). Playlists: `.m3u` and
  `.m3u8`, opened from the file browser.
- **Database (4.2):** Settings › General Settings › Database: **Initialize
  Now** builds it, **Update Now** finds new and deleted files, **Auto
  Update** updates it **each time the player starts** (not right after a
  sync), so the library-scan step says so (2026-12-07). The menu sits under
  General Settings in `apps/menus/settings_menu.c`.
- **`database.ignore` / `database.unignore`:** a file with that name in a
  folder keeps the folder out of the database, or brings a subfolder back
  in. Same names as Q2 Pod's markers. In every Rockbox firmware entry's
  `reservedItems.reservedAnywhereNames` since 2026-12-07 (the maintainer's
  decision), so QueueSync never deletes one.
- **Automatic Resume (8.9):** under General Settings; needs the database,
  and offers to build it when turned on. **Resume on automatic track
  change** can be limited to folders (the manual's example: `/podcast`).
- **Album art (appendix C, 7.22):** embedded art first by default (JPEG in
  ID3v2 or MP4 tags; setting **Album Art**: Prefer Embedded / Prefer Image
  File / Off), then `<track>`, `<album>`, `cover` (.jpeg, .jpg, .bmp)
  beside the song, `folder.jpg`, `/.rockbox/albumart/<artist>-<album>`,
  then the parent folder's `<album>` and `cover`. Release 4.0: baseline
  JPEG only, and PictureFlow can't use embedded art. Current builds also
  decode progressive JPEGs, at reduced resolution.
- **Version:** Menu › System › Rockbox Info (matches `versionLocation`).
- **Recordings:** the manual says clearing the recording folder puts
  recordings at the drive's root, but the default (`rec path`,
  `apps/settings_list.c`) is `REC_BASE_DIR`, `/Recordings` on these
  players (`firmware/export/rbpaths.h`). `Recordings` stays reserved.
- **`Playlists`:** Rockbox's playlist catalog also defaults to `/Playlists`
  (`PLAYLIST_CATALOG_DEFAULT_DIR`), the folder QueueSync writes to.
  Playlists saved on the player are safe: QueueSync never overwrites or
  removes a file there it didn't write (`PlaylistWriter.plan`).

## "Other Rockbox player" (#45)

Any player running Rockbox that has no definition of its own. Offered when
a drive's USB manufacturer is "Rockbox.org" and no model's definition
matches (`recognition.isFallback`), and in the setup list for a card in a
card reader. Facts that differ by model (screen, drives' sizes) are guesses
on the safe side.

### Sources

Checked 2026-12-02: Rockbox's source, as for the Clips and the iPod. Every
Rockbox build names itself "Rockbox.org" over USB; SD-based players name
their disks "Internal Storage" and "SD Card Slot" (`sd.c`), hard-drive
players the drive's own name (`ata.c`).

### Why the entry says what it does

- **`recognition.usbSignatures`:** whatever IDs the player keeps, Rockbox's
  USB stack names itself. A model's own definition always wins.
- **`storage.keepsFirmwarePartition`:** some Rockbox players (iPods) start
  from a partition before the music volume: never suggest erasing a disk of
  an unknown model.
- **`storage.drives`:** built-in memory gives no hint, so any disk that
  isn't Rockbox's "SD Card Slot" is taken for it: flash players' "Internal
  Storage" and hard drives' own names alike. Playlist paths are relative,
  so neither drive needs a mount path. No size limits: the model is
  unknown.
- **`baseFeatures.albumCovers`:** the screen is unknown. 240 px baseline
  JPEGs suit the usual 320 × 240 colour screens; a player without album art
  ignores the files.

## Photos: the image viewer (#186)

Checked 2026-12-12 in Rockbox's source (GitHub mirror, master):
`manual/plugins/imageviewer.tex` and `apps/plugins/imageviewer/`.

- Opens BMP, JPEG, PNG and GIF (PPM on colour screens) "from the File
  Browser"; next and previous image in the folder; slideshow from its menu
  (1 to 20 seconds).
- Progressive JPEG only on colour screens (`HAVE_LCD_COLOR`); QueueSync
  writes baseline JPEGs anyway. Downscales by powers of two, up to 8x, to
  fit the screen and the plugin buffer (512 KiB on the iPod Video and Clip
  Zip, 2 MiB on the iPod classic and Eros Q native). No hard pixel limit.
- Built for every target with plugins (no per-target gate in
  `apps/plugins/SUBDIRS`).
- Screens (target configs): iPod Video and classic 320 × 240 colour, Clip
  Zip 96 × 96 colour, Eros Q native (HiFi Walker H2 / Surfans F20) 320 ×
  240 colour; iPod mini 2-bit grey, Clip+ 1-bit.
- Photos on for the colour screens, in `Photos` at twice the screen
  (decided 2026-12-12: the grey iPod mini and Clip+ left out). Other
  Rockbox player stays off: its screen isn't known.
