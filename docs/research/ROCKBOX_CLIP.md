# Rockbox on the Sansa Clip+ and Clip Zip: research notes

Checked 2026-12-01 for step 6 of "Players with more than one drive" (#19)
and Rockbox (#40). Nobody on the project has either player, so every fact
here is 🔶 until a device check (docs/DEVICE_CHECKS.md, "Two-drive
players"). Facts come from Rockbox's source (GPL-2.0; we use facts, not
code) at https://github.com/Rockbox/rockbox, `master`. The Rockbox manual
and wiki pages refused automated reads at first, so the manual's own
source (`manual/*.tex`) stood in for it; on 2026-12-07 the built manual
was read (see [ROCKBOX.md](ROCKBOX.md)).

Only Rockbox is defined. SanDisk's original firmware is left out, and
QueueSync doesn't install or update Rockbox (decided 2026-12-01).

## USB identity

| | Clip+ | Clip Zip |
|---|---|---|
| Vendor ID | `0x0781` (SanDisk) | `0x0781` |
| Product ID | `0x74d1` | `0x74e5` |

From `firmware/export/config/sansaclipplus.h` and `sansaclipzip.h`
(`USB_VENDOR_ID`, `USB_PRODUCT_ID`). Rockbox reuses SanDisk's mass storage
IDs (a 2013 Arch Linux report lists `0781:74d1 SanDisk Corp. Sansa Clip+
(msc)` on Rockbox), but its own strings tell it apart
(`firmware/usbstack/usb_core.c`): manufacturer `Rockbox.org`, product
`Rockbox media player`. The definitions need the IDs and the manufacturer.

## Two drives, one USB device

- Both configs: `HAVE_MULTIDRIVE`, `NUM_DRIVES 2`, `STORAGE(0, SD)`. Drive 0
  is the built-in memory, drive 1 the microSD slot (`sd-as3525.c`:
  `INTERNAL_AS3525 0`, `SD_SLOT_AS3525 1`).
- `firmware/usbstack/usb_storage.c`: one USB device, one LUN per drive
  (GET MAX LUN returns `storage_num_drives() - 1`). Only the slot's LUN is
  removable; with no card in, it answers MEDIUM NOT PRESENT. So the Mac
  sees two disks hanging off one USB device: the siblings of #19.
- SCSI INQUIRY (`firmware/drivers/sd.c`, `sd_get_info`): vendor
  `Rockbox`, product `Internal Storage` for drive 0 and `SD Card Slot` for
  drive 1, revision `0.00`. These are the drives' disk models, the
  recognition hints.
- On START STOP UNIT (an eject) Rockbox flushes before the host cuts power.
  Whether the player leaves USB mode only after both disks are ejected is
  a device check.

## Paths on the player

- The built-in memory is `/`. The card is a volume inside it, named
  `<` + `microSD` + volume number + `>` (`firmware/export/mv.h`:
  `SD_VOL_DEC "microSD"`, `VOL_START_TOK '<'`, `VOL_END_TOK '>'`), so
  `/<microSD1>` with one card. Used as each drive's mount path.
- Playlists (`apps/playlist.c`, `format_track_path`): an absolute path is
  kept, backslashes become `/`, a relative path is joined to the
  playlist's folder, and `#` lines are skipped. Extensions `.m3u` and
  `.m3u8` (`apps/filetypes.c`); anything but `.m3u` is read as UTF-8.
  QueueSync writes relative `.m3u8`, so a card's playlists work wherever
  its volume is.
- Default playlist folder: `/Playlists` on the built-in memory
  (`firmware/export/rbpaths.h`, `PLAYLIST_CATALOG_DEFAULT_DIR`). Playlists
  open from the file browser, so the card's own `Playlists` folder works
  too; no import.
- Rockbox's own folder: `.rockbox` (themes, codecs, settings, database,
  `albumart`), on the built-in memory.

## Formats

`lib/rbcodec/metadata/metadata.c`: MP3, AAC (`m4a`, `m4b`, `mp4`), ALAC,
WAV and AIFF all play: every format Apple's apps give. FLAC too
(Rockbox's manual), in `playableFormats` since 2026-12-07.

## Covers

- Clip+: 128 × 64, 1-bit (`LCD_DEPTH 1`), no `HAVE_ALBUMART`, no JPEG. No
  album art at all.
- Clip Zip: 96 × 96, 16-bit colour, `HAVE_ALBUMART`, `HAVE_JPEG`.
- Rockbox's manual (appendix C, read 2026-12-07) and
  `apps/recorder/albumart.c`, in order: embedded art (JPEG in ID3v2 or MP4
  tags; the default **Album Art** setting, Prefer Embedded), then
  `<track>.jpeg/jpg/bmp`, `<album>.…`, `cover.…` beside the song,
  `folder.jpg`, `.rockbox/albumart/<artist>-<album>.…`, then `<album>` and
  `cover` in the parent folder. (An earlier note put the parent before
  `.rockbox/albumart/`; the code and manual don't.) The theme sets the
  size shown. Release 4.0's manual says only baseline JPEGs decode;
  current builds also decode progressive ones, at reduced resolution.
  QueueSync's `cover.jpg` is baseline and kept small (the screen is 96 px).

## Database and resume

- `manual/rockbox_interface/tagcache.tex` and `apps/menus/settings_menu.c`:
  **Settings › General Settings › Database** has **Auto Update** (off by
  default), **Initialize Now** and **Update Now**. The file browser works
  without the database. Scan paths default to `/`, which takes in the
  card's volume (to check on a device).
- **Settings › General Settings › Automatic Resume** (`autoresume enable`,
  needs the database) keeps your place per file; **Resume on automatic
  track change** can be `never`, `all` or **In custom directories only**
  (`autoresume next track paths`). That's how audiobooks and podcasts keep
  their place.

## Storage

- FAT (`HAVE_FAT16SUPPORT`; Rockbox on these players reads FAT32, not
  exFAT). Built-in memory: Clip+ 2, 4 or 8 GB; Clip Zip 4 or 8 GB
  (SanDisk's specs, from memory: to check). Cards over 32 GB must be
  formatted FAT32.

## Still to check on a device

Volume names (SanDisk formats the built-in memory with a name; Rockbox
doesn't rename it), the disk models above as macOS reports them, both disks
on one USB device, `/<microSD1>` in the file browser, the database taking
in the card, leaving USB mode after both ejects.

## Why the definitions say what they do

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's. The two Clips share every value but their USB product ID, name and
screen; Rockbox facts that hold on any player are in
[ROCKBOX.md](ROCKBOX.md).

Sources (checked 2026-12-01): Rockbox's source
(https://github.com/Rockbox/rockbox), GPL-2.0 licensed: the player's config,
USB storage, volume names, playlists, album art, codecs and menus (we use
facts, not code), and the Rockbox manual's source (`manual/`) for the
database and Automatic Resume. Nothing is checked on a device yet: no one
on the project has one.

- **`recognition.usbSignatures`:** Rockbox keeps SanDisk's vendor and
  product IDs but names itself: manufacturer "Rockbox.org", product
  "Rockbox media player". Both must match, so a Clip on SanDisk's firmware
  (which QueueSync doesn't support) isn't taken for one.
- **`storage.fileSystems`:** Rockbox reads FAT (FAT32 for anything over
  2 GB), not exFAT.
- **`storage.partitionTableHiddenOverUSB`** false: the whole disk comes
  over USB, partition table and all.
- **`storage.nameRules.maximumBytes` 100:** Rockbox's whole path limit is
  260 bytes (`MAX_PATH`); 100 per name leaves room for the folders.
- **`storage.reservedFreeBytes` 50 MB:** Rockbox needs little: its database
  and settings.
- **`storage.cardOnlyMusicScope`** whole card: the database scans
  everything from `/`.
- **`storage.drives`:** one USB device, two LUNs. Rockbox reports the disk
  vendor "Rockbox" and the model "Internal Storage" or "SD Card Slot". The
  card is a volume inside the built-in memory's tree on the player:
  `/<microSD1>`.
- **`baseFeatures.music`:** Rockbox plays MP3, AAC (.m4a, .m4b), ALAC, WAV
  and AIFF, and FLAC (listed since 2026-12-07, the maintainer's decision).
- **`baseFeatures.playlists`:** `.m3u8` (UTF-8) with paths relative to the
  playlist, which Rockbox joins to the playlist's folder: they hold on the
  card wherever its volume is. `Playlists` is Rockbox's default playlist
  folder. Playlists open from the file browser; no import. No limit is
  known.
- **`baseFeatures.albumCovers`, Clip+:** none. 128 × 64 pixels, one bit
  deep: Rockbox has no album art for it.
- **`baseFeatures.albumCovers`, Clip Zip:** 96 × 96 colour. Rockbox looks
  for embedded art first, then beside the song for `<track>`, `<album>`,
  `cover` (.jpeg, .jpg or .bmp), then `folder.jpg`; release 4.0 decodes
  only baseline JPEGs, which is what QueueSync writes. The theme sets the size shown; 200 px is twice the
  screen and quick for the player to scale.
