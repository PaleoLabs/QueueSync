# Rockbox on the iPod 5th generation (Video, 5G and 5.5G): research notes

Checked 2026-12-02 for "Rockbox on the iPod 5th generation" (#52), from
Rockbox's source (GPL-2.0; we use facts, not code) at
https://github.com/Rockbox/rockbox, `master`: one build, `ipodvideo`,
covers the 5G and the 5.5G (30, 60 and 80 GB). Checked on the maintainer's 5.5G
(30 GB) on 2026-12-03 and 2026-12-04: see
[DEVICE_CHECKS.md](../DEVICE_CHECKS.md) §14. Re-checked against Rockbox's
manual on 2026-12-07 (below).

Only Rockbox is defined. Apple's firmware (disk mode) wants iTunes'
database, not folders: **won't do** (the maintainer, 2026-12-07: not worth it).
QueueSync doesn't install or update Rockbox.

## Rockbox manual (read 2026-12-07)

`download.rockbox.org` now answers with a bot check, so the built PDF
couldn't be downloaded this time. Read instead: the manual's own LaTeX
source on `master` (`manual/platform/ipodvideo.tex`,
`manual/getting_started/installation.tex` and `ipod_install.tex`,
`manual/appendix/album_art_info.tex`), which is what the PDF is built
from. `ROCKBOX.md` has the earlier PDF read (current and 4.0).

- **FAT32 only:** Rockbox works only on an iPod set up by iTunes for
  Windows, not one set up on a Mac (HFS+); converting is on Rockbox's
  `IpodConversionToFAT32` wiki page, and a FAT32 iPod still works with a
  Mac. Agrees with the definition and the Help page.
- **The bootloader is on the disk** (`HAVE_RB_BL_ON_DISK`); ipodpatcher
  (or Rockbox Utility) writes it to Apple's firmware partition. Agrees
  with `keepsFirmwarePartition`. The bootloader chooses between Rockbox
  and Apple's firmware, as the Help page says.
- **Music iTunes put on the iPod** is hidden in `iPod_Control` under
  changed names; Rockbox shows it only through the database. QueueSync
  never touches `iPod_Control` (reserved).
- **Album art:** the search order is as in "Screen and covers" below
  (embedded first). The current manual decodes progressive JPEGs too (at
  reduced resolution); 4.0 is baseline only. QueueSync writes baseline.
- **Big drives (flash mods):** FAT32 partitions up to 2 TiB; Windows'
  own format tool won't make FAT32 over 32 GiB (GParted, or an iTunes
  restore on Windows). Rockbox 3.15 and older corrupt data on many flash
  mods. Nothing in the definition depends on this.
- Nothing in the manual contradicts the definition or the Help page.

## USB identity

- `firmware/export/config/ipodvideo.h`: `USB_VENDOR_ID 0x05ac`,
  `USB_PRODUCT_ID 0x1209`. These are Apple's own IDs: the iPod in Apple's
  disk mode shows the same pair.
- `firmware/usbstack/usb_core.c`: manufacturer `Rockbox.org`, product
  `Rockbox media player`, the same on every Rockbox player. Apple's disk
  mode says `Apple Inc.`. So the definition needs the IDs **and** the
  manufacturer, like the Clip+ and Clip Zip: then an iPod booted into
  Apple's firmware isn't taken for a Rockbox one.
- `HAVE_USBSTACK`: Rockbox's own USB mass storage, with its USB screen.

## One drive; its disk model is the hard drive's

- `CONFIG_STORAGE STORAGE(0, ATA)`, no `HAVE_MULTIDRIVE`: one drive, one
  LUN, one disk on the Mac.
- SCSI INQUIRY (`firmware/usbstack/usb_storage.c`, `fill_inquiry`) copies
  the storage driver's strings. For ATA (`firmware/drivers/ata-common.c`,
  `ata_get_info`) they're the hard drive's own ATA model name, cut in two:
  its first 8 characters are the vendor, the next 16 the product, and the
  firmware revision's first 4 the revision. A Toshiba drive whose model is
  `TOSHIBA MK3008GAL` shows vendor `TOSHIBA`, model `MK3008GAL`.
- So the disk model depends on which drive is inside, and on any flash
  mod (iFlash and similar boards report their own names). It can't be a
  recognition hint; recognise by USB IDs and manufacturer only.
- The INQUIRY marks the disk removable (`DEVICE_REMOVABLE`), as on the
  Clips, so QueueSync's "not removable" refusal doesn't apply.

## Sector size over USB: the FAT volume's

- `ipodvideo.h`: `MAX_VIRT_SECTOR_SIZE 2048`, `DEFAULT_VIRT_SECTOR_SIZE
  2048`, `MAX_PHYS_SECTOR_SIZE 1024`.
- The drive itself always uses 512-byte sectors (`ata-common.c`; the
  logical size must be 512 or `disk.c` panics, since
  `MAX_VARIABLE_LOG_SECTOR` is off).
- `firmware/common/disk.c`, `disk_mount`: for each partition Rockbox tries
  multipliers 1, 2 and 4 (up to 2048 / 512) on the partition's start until
  `fat_mount` succeeds, and keeps that multiplier. With no partition table
  (a "superfloppy") the multiplier is the FAT's bytes per sector / 512.
  GPT is looked for at 512 and at 2048 bytes.
- `usb_storage.c`: USB block size = 512 × that multiplier; block count =
  drive sectors / multiplier.
- So **the Mac sees the sector size the FAT volume was made with**: 2048
  bytes on an iPod iTunes formatted for Windows (Apple formats the 5G with
  2048-byte sectors, which is why Rockbox has this), 512 on a disk
  formatted elsewhere. With no FAT volume it reports 2048.
- QueueSync works in bytes and files: Disk Arbitration's sizes are bytes,
  and macOS's FAT driver reads 2048-byte-sector FAT32. Nothing in
  QueueSync assumes 512-byte sectors. A device check confirms macOS mounts
  it over Rockbox's USB.

## Partition layout: a firmware partition, then FAT32

- Rockbox needs a Windows-formatted iPod (FAT32); a Mac-formatted one
  (Apple Partition Map, HFS+) must be restored as Windows first, which
  erases it. Rockbox Utility says so.
- An iPod formatted for Windows has a Master Boot Record with two
  partitions: first Apple's firmware partition (type `0x00`, about
  80–130 MB, holding Apple's firmware and, once Rockbox is installed, its
  bootloader), then the FAT32 data partition filling the rest.
- Rockbox reads the MBR (`disk.c`) and skips empty-type entries other than
  the first, so it mounts the FAT32 partition.
- **macOS:** its MBR reader skips entries of type `0x00` as unused, so the
  Mac should show one partition, the FAT32 volume, on a Master Boot Record
  disk (to confirm: `diskutil list` with Rockbox's USB screen up). The
  volume then fills over 99% of the disk, above `CardPartitions`'s 97%.
- **Danger in QueueSync's layout check.** `CardFormatAdvice` warns about
  any other partition and gives Disk Utility steps to **erase** the disk.
  On an iPod that erases Apple's firmware and Rockbox's bootloader: the
  iPod won't start until restored. If macOS does show the firmware
  partition, or a scheme check ever fires (an iPod that's still
  Mac-formatted), that advice must not appear. Done: the definition's
  `keepsFirmwarePartition` turns off all layout advice for the iPod
  (checked on the device: no warning).
- The FAT32 volume's name is the iPod's name from iTunes (FAT limits it to
  11 characters, upper case): `IPOD` on the maintainer's iPod.
- `partitionTableHiddenOverUSB: false` and `partitionScheme:
  .masterBootRecord`, as on the Clips.

## Screen and covers

- 320 × 240, 16-bit colour (`LCD_DEPTH 16`, RGB565), `HAVE_ALBUMART`,
  `HAVE_JPEG`.
- Default theme for 320 × 240 is cabbiev2
  (`wps/WPSLIST`: `wps.320x240x(16|24|32): cabbiev2.320x240x16.wps`). Its
  Now Playing screen shows album art at **120 × 120**
  (`%Cl(0,0,120,120,c,c)`), scaled to fit.
- Rockbox looks for covers as on the Clips (manual appendix C,
  `apps/recorder/albumart.c`): embedded art first (Prefer Embedded is the
  default), then `<track>`, `<album>`, `cover` (.jpeg, .jpg, .bmp) beside
  the song, `folder.jpg`, `.rockbox/albumart/`, then the parent folder.
  Release 4.0 decodes only baseline JPEGs, which is what QueueSync writes.
- Cover size (in the definition): **240 px**, twice the default theme's 120 and the
  screen's height, so bigger themes still look sharp and the player
  scales quickly. (The Clip Zip uses 200 px for its 96 × 96 screen.)

## The rest, as on every Rockbox player

The same values as every Rockbox player ([ROCKBOX.md](ROCKBOX.md)), as in
`ROCKBOX_CLIP.md`: Rockbox's codecs play every format Apple's apps give;
relative `.m3u8` playlists in `/Playlists`, opened from the file browser;
the database (Settings › General Settings › Database) and Automatic Resume
for audiobooks and podcasts; `.rockbox` holds Rockbox's own files;
`Recordings` is reserved. Version: System › Rockbox Info.

Different from the Clips: one drive, a hard drive (or flash mod) of up to
80 GB (240 GB and more with a mod), no card, `/` as the mount path.

## Device checks (done 2026-12-03 and 2026-12-04)

Results are in [DEVICE_CHECKS.md](../DEVICE_CHECKS.md) §14: all as
expected, except a block size of 512 (that iPod's FAT volume was made with
512-byte sectors; nothing depends on it). Apple's disk mode: a set-up iPod
is known by its volume and syncs; the page now says "Connected" (#64).
What was checked, with Rockbox's USB screen up:

- `system_profiler SPUSBHostDataType`: vendor ID `0x05ac`, product ID
  `0x1209`, manufacturer `Rockbox.org`, product `Rockbox media player`.
- `ioreg -r -c IOMedia -l` (or Disk Utility): the disk's vendor and
  model (the hard drive's name, or the flash mod's), block size 2048.
- `diskutil list` and `diskutil info`: Master Boot Record, one partition
  or two (is the firmware partition shown?), FAT32 volume name, removable,
  ejectable.
- A full sync: music, playlists, covers in Now Playing, audiobooks and
  podcasts with Automatic Resume, eject and the iPod leaving USB mode.
- The same iPod in Apple's disk mode (hold Select + Play while it starts).
  A new iPod there isn't recognised as a Rockbox one, but one already set
  up is probably still known by its volume, as a card in a card reader is.
  Syncing then is harmless (Apple's firmware ignores the folders; Rockbox
  sees them next start).

## Why the definition says what it does

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's. Apple's own firmware isn't defined: it wants iTunes' database, not
folders. Rockbox facts shared with the other players are in
[ROCKBOX.md](ROCKBOX.md).

Sources (checked 2026-12-02): Rockbox's source
(https://github.com/Rockbox/rockbox), GPL-2.0 licensed: the `ipodvideo`
config, USB storage, disk and sector handling, the default theme. We use
facts, not code. Checked on a 5.5G iPod (#52, 2026-12-03 and 04) and
against Rockbox's manual source (2026-12-07).

- **`recognition.usbSignatures`:** Rockbox keeps Apple's IDs, which Apple's
  disk mode also shows, but names itself "Rockbox.org". Both must match.
  The disk's model is the hard drive's own (or a flash mod's), so it's no
  hint.
- **`storage.fileSystems`:** Rockbox needs an iPod formatted for Windows:
  FAT32.
- **`storage.keepsFirmwarePartition`:** Apple's firmware partition (and
  Rockbox's bootloader) comes before the music volume: never suggest
  erasing the disk.
- **`storage.nameRules.maximumBytes` 100:** Rockbox's whole path limit is
  260 bytes (`MAX_PATH`).
- **`storage.cardOnlyMusicScope`** whole card: the database scans
  everything from `/`.
- **No `storage.drives`:** one drive, the hard drive (or flash mod): the
  single default drive, as on any one-drive player. Its USB sectors are the
  FAT volume's (2048 bytes as iTunes formats it), which QueueSync never
  needs to know.
- **`baseFeatures.albumCovers`:** 320 × 240 colour. The default theme
  (cabbiev2) shows covers at 120 × 120; 240 px is twice that and the
  screen's height, so bigger themes stay sharp. Baseline JPEG, as release
  4.0 needs.
- **`iPod_Control` in the firmware's `reservedRootNames`:** iTunes' folder
  (its music and database, still there for Apple's firmware) is never
  touched or offered as card-only music.
