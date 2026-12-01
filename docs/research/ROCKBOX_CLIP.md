# Rockbox on the Sansa Clip+ and Clip Zip: research notes

Checked 2026-12-01 for step 6 of "Players with more than one drive" (#19)
and Rockbox (#40). Nobody on the project has either player, so every fact
here is 🔶 until a device check (docs/DEVICE_CHECKS.md, "Two-drive
players"). Facts come from Rockbox's source (GPL-2.0; we use facts, not
code) at https://github.com/Rockbox/rockbox, `master`. The Rockbox manual
and wiki pages refused automated reads, so the manual's own source
(`manual/*.tex`) stands in for it.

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
WAV and AIFF all play: every format Apple's apps give.

## Covers

- Clip+: 128 × 64, 1-bit (`LCD_DEPTH 1`), no `HAVE_ALBUMART`, no JPEG. No
  album art at all.
- Clip Zip: 96 × 96, 16-bit colour, `HAVE_ALBUMART`, `HAVE_JPEG`.
- `apps/recorder/albumart.c`, in order: `<track>.jpg/jpeg/bmp`,
  `<album>.…`, `cover.jpg/jpeg/bmp` beside the song, `folder.jpg`, the
  same in the parent folder, then `.rockbox/albumart/<artist>-<album>.…`.
  Embedded art is a separate path. The theme sets the size shown; the
  manual (Clip Zip) says only baseline JPEGs decode. QueueSync's
  `cover.jpg` is baseline and kept small (the screen is 96 px).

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
