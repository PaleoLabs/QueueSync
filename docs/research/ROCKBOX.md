# Rockbox on any player, and "Other Rockbox player": research notes

Why the Rockbox firmware entries, and the "Other Rockbox player" entry
(`rockbox.other`), in `QueueSync/Core/Players/BuiltInPlayers.json` say what
they do. Moved here from the Swift definitions when the built-in players
became a JSON catalog (#55); JSON can't hold comments. Field names are the
JSON's. Model notes: [ROCKBOX_CLIP.md](ROCKBOX_CLIP.md),
[ROCKBOX_IPOD_VIDEO.md](ROCKBOX_IPOD_VIDEO.md),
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
