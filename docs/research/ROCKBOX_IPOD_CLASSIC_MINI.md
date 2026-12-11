# Rockbox on the iPod classic and iPod mini: research notes

Checked 2026-12-11 for "Rockbox on the iPod Classic and iPod mini" (#155),
from Rockbox's source (GPL-2.0; we use facts, not code) at
https://github.com/Rockbox/rockbox, `master`, and its manual's LaTeX source
there. Done the way [ROCKBOX_IPOD_VIDEO.md](ROCKBOX_IPOD_VIDEO.md) was; the
facts every Rockbox player shares are in [ROCKBOX.md](ROCKBOX.md). Then
fact-checked the same day by a second reader against the same files,
Rockbox Utility's `rbutil.ini`, mks5lboot's README and freemyipod.org; its
corrections are in. The iPod mini was checked on a device on 2026-12-11
(see "Device checks"); the classic's facts are 🔶 until someone checks one.

Only Rockbox is defined, as for the iPod Video: Apple's firmware wants
iTunes' database, not folders (**won't do**, 2026-12-07). QueueSync doesn't
install or update Rockbox.

## Builds and their status

- `tools/builds.pm` lists `ipod6g` ("iPod 6th gen (Classic)"),
  `ipodmini1g` ("iPod Mini 1st gen") and `ipodmini2g` ("iPod Mini 2nd
  gen") with `status => 3`, which that file defines as **stable**, the
  same as `ipodvideo`. The issue's worry that the Classic build is less
  mature than the Video's is historical: it's a stable target now.
- `ipodmini2g` uses the `ipodmini1g` manual and icon (`manual =>
  'ipodmini1g'`): one manual, `manual/platform/ipodmini1g.tex`, for both.
- `ipod6g` is one build for every iPod classic (80, 120 and 160 GB, thick
  and slim). `manual/getting_started/installation.tex`: "Rockbox itself
  will function correctly on all 6th/7th generation iPod Classic models."
- Same page: Apple's own firmware on the early Classics (MB029, MB145,
  MB147, MB150) handles drives only up to 128 GiB, and starting Apple's
  firmware with a bigger (flash-modded) drive "will result in massive data
  corruption". Rockbox isn't affected. Worth a line on the Help page.

## USB identity

From `firmware/export/config/`:

| Build | `USB_VENDOR_ID` | `USB_PRODUCT_ID` | `MODEL_NAME` |
|---|---|---|---|
| `ipod6g` | `0x05AC` | `0x1261` | Apple iPod Classic/6G |
| `ipodmini1g` | `0x05ac` | `0x1205` | Apple iPod Mini 1g |
| `ipodmini2g` | `0x05ac` | `0x1205` | Apple iPod Mini 2g |
| `ipodvideo` (for comparison) | `0x05ac` | `0x1209` | Apple iPod Video |

- Rockbox Utility's `utils/rbutilqt/rbutil.ini` lists the same IDs
  (`0x05ac1261`, `0x05ac1205`). They're Apple's vendor ID; that Apple's
  disk mode shows the same product IDs on these two models isn't
  documented anywhere we read (it does on the Video). Unverified. Rockbox's
  USB stack (`HAVE_USBSTACK` on all three) names itself `Rockbox.org` /
  `Rockbox media player` (`firmware/usbstack/usb_core.c`, as on every
  Rockbox player). So, as for the Video, recognition needs the IDs **and**
  the manufacturer.
- **The two minis share one product ID**, so they can't be told apart over
  USB. Nothing QueueSync does differs between them (same screen, storage
  and build options apart from the audio chip, CPU and wheel), so **one
  definition covers both**.
- The Classic's `HAVE_BOOTLOADER_USB_MODE`: its Rockbox bootloader has a
  USB mode of its own, with the same IDs and Rockbox's USB stack, so it's
  recognised the same way.

## One drive; its disk model is the drive's own

- All three: `CONFIG_STORAGE STORAGE(0, ATA)`, no `HAVE_MULTIDRIVE`: one
  drive, one disk on the Mac.
- The Classic's driver (`firmware/target/arm/s5l8702/ipod6g/storage_ata-6g.c`)
  includes `firmware/drivers/ata-common.c`, whose `ata_get_info` copies the
  drive's ATA IDENTIFY model into the USB vendor (8 characters) and product
  (16), as on the Video. The minis use the PP502x ATA driver, the Video's.
- So the disk model is the drive's (the Classic's Toshiba or Samsung hard
  drive; the mini's Hitachi or Seagate Microdrive) or a flash or
  CompactFlash mod's. It can't be a hint: recognise by USB IDs and
  manufacturer only. This answers the issue's flash-mod point (iUpgrader's
  1 TB Classic and the like).
- The Classic's driver also speaks CE-ATA (the thin 120 GB and 160 GB
  drives) and LBA48 (`HAVE_LBA48`), and `MAX_VARIABLE_LOG_SECTOR 4096`
  ("support 512n and 4Kn drives"): flash mods with 4 KB sectors work.

## Sector size over USB

- Classic: `MAX_VIRT_SECTOR_SIZE 4096`, `DEFAULT_VIRT_SECTOR_SIZE 4096`,
  `MAX_PHYS_SECTOR_SIZE 4096`. As on the Video, the Mac sees the sector
  size the FAT volume was made with, up to 4096.
- Minis: none of these, so 512 bytes.
- QueueSync works in bytes and files and doesn't depend on it (see the
  Video's note).

## Partitions and the bootloader

- **FAT32 only**, as on the Video. `manual/getting_started/installation.tex`,
  for every iPod: Rockbox "only works on iPods formatted with the FAT32
  filesystem (i.e. iPods initialised by iTunes for Windows)". For the
  Classic, `manual/getting_started/ipod6g_install.tex` adds:
  "Please make sure that your iPod is formatted using FAT32 (a.k.a.
  WinPod) before attempting to install the bootloader! Installation will
  not work on HFS/HFS+ iPods (a.k.a. MacPods)." The minis use the shared
  iPod install chapter (`ipod_install.tex`, ipodpatcher), like the Video.
- **Mini:** the bootloader is installed by ipodpatcher (`ipod_install.tex`;
  `rbutil.ini`: `bootloadermethod=ipod`), as on the Video, which puts it in
  Apple's firmware partition. That the mini's disk is laid out like the
  Video's (Master Boot Record, Apple's firmware partition, then FAT32) is
  from the Video and ipodpatcher's method, not stated in Rockbox's docs.
  To check on a device.
- **Classic:** a different install. On a Mac the manual installs the
  bootloader with **mks5lboot** with the iPod in **DFU mode** (`mks5lboot
  --bl-inst bootloader-ipod6g.ipod`); on Linux, Rockbox with Rockbox
  Utility, then the bootloader with mks5lboot; on Windows, both with
  Rockbox Utility. `rbutil.ini` has an `s5l` bootloader method for the
  Classic (the wiki: since 1.4.1); whether it works on macOS isn't stated.
- mks5lboot's README (`utils/mks5lboot/README`): it installs "a dual
  bootloader" into the NOR flash, beside Apple's boot code: **MENU** or
  Hold starts Apple's firmware, **SELECT + PLAY** Apple's disk mode,
  **SELECT + RIGHT** the bootloader's own USB mode, anything else Rockbox.
  `rockbox.ipod` itself is on the FAT32 volume (`BOOTFILE`, in
  `.rockbox`).
- `ipod6g.tex` and `ipodmini1g.tex` set `HAVE_RB_BL_ON_DISK`, but so does
  every iPod's file, flash iPods included, and nothing in the manual tests
  it: it says nothing about either player.
- The Classic's disk layout isn't stated in Rockbox's docs either. A
  Windows-formatted Classic is taken to be like the Video's (Apple's
  firmware partition, then FAT32). The manual adds that Rockbox reads GPT
  disks too (for drives over 2 TiB), so a big flash mod may be GPT: that
  doesn't matter here, since `keepsFirmwarePartition` turns all layout
  advice off.
- So `keepsFirmwarePartition: true` for both, as for the Video: erasing
  the disk removes Rockbox and Apple's firmware image (and on the mini
  Rockbox's bootloader). What the Classic's bootloader does with an erased
  disk isn't documented; a restore needs Finder or iTunes. Never suggest
  erasing.
- `partitionScheme: mbr`, `partitionTableHiddenOverUSB: false`, mount
  path `/`, as on the Video.

## Screen and covers

- **Classic:** 320 × 240, `LCD_DEPTH 16`, `HAVE_ALBUMART`, `HAVE_JPEG`:
  the Video's screen. Default theme cabbiev2 320 × 240 (`wps/WPSLIST`),
  album art at 120 × 120 in Now Playing. **Cover size 240 px**, as on the
  Video.
- **Mini:** 138 × 110, `LCD_DEPTH 2` (4 shades of grey), `HAVE_ALBUMART`,
  `HAVE_JPEG`. Default theme `cabbiev2.138x110x2.wps`
  (`wps.138x110x2` in `WPSLIST`), album art at **55 × 55**
  (`%Cl(0,0,55,55,c,c)`), in grey. **Cover size 110 px**: twice the
  default theme's 55 and the screen's height, the Video's rule. Smaller
  files also load faster on the mini's slower chip (PP5020 on the 1G,
  PP5022 on the 2G).

## Storage adapters (Classic)

freemyipod.org's Classic bootloader page (read through a summary, marked
historical) warns that some SD or mSATA adapters "may break file transfer
in Rockbox or Bootloader USB mode" and can corrupt the file system. Forum
posts (search snippets only, not read) say the same of some mini
CompactFlash mods. Nothing QueueSync can detect; Rockbox's matter, not the
definition's.

## The rest, as on every Rockbox player

Rockbox's codecs (all five of Apple's formats, and FLAC); relative
`.m3u8` playlists in `/Playlists`; the database (Settings › General
Settings › Database) and Automatic Resume for audiobooks and podcasts;
`.rockbox` for Rockbox's own files; `Recordings` reserved (the Classic has
`HAVE_RECORDING`); `iPod_Control` (iTunes' folder) reserved as on the
Video. Version: System › Rockbox Info.

## One entry each, not the Video's

The issue asked whether they can share the Video's definition. They can't
share its entry: the USB product IDs differ (one signature per entry, as
the Clip+ and Clip Zip do), and so do the names, covers (mini) and Help
pages (the Classic installs differently). Like the Clips and the Video,
each is its own file under `PlayerDefinitions/players/`, repeating
Rockbox's shared firmware values; `BuiltInPlayerCatalogTests` checks they
haven't drifted apart. A Rockbox base for the three iPods was not made: no
Rockbox player uses a base yet, and that change belongs with all of them.

## Why the definitions say what they do

- **`recognition.usbSignatures`:** Apple's IDs and "Rockbox.org", as on the
  Video. `0x1261` for the Classic, `0x1205` for both minis.
- **`storage.keepsFirmwarePartition`:** Apple's firmware partition before
  the music volume (and on the mini, Rockbox's bootloader in it).
- **`baseFeatures.albumCovers.maximumPixels`:** 240 (Classic), 110 (mini).
- **`identity.fullName`:** "iPod classic" and "iPod mini", Apple's own
  spelling. Short names the same, so the browser column says "On iPod
  classic". The drive's word is "iPod", as on the Video.
- **`identity.symbolName`:** `ipod`, a screen with a wheel.

## Device checks

**iPod mini, 2026-12-11:** a flash-modded mini (256 GB, "Adapter 3rd
Gen" adapter) on Rockbox, everything as this note expected:

- USB `05ac:1205`, `Rockbox.org`, `Rockbox media player`; the setup window
  had Rockbox already chosen (#181).
- Master Boot Record even at 256 GB; only the FAT32 volume is listed, as
  the second partition, 41 MB in, after Apple's hidden one. 512-byte
  blocks, removable. No "Card Format" warning.
- A small sync without errors; music in Files and in Database after
  Initialize Now; a relative `.m3u8` from Files › Playlists plays; the
  110 px `cover.jpg` shows in Now Playing on cabbiev2; an audiobook
  resumed where it stopped with Automatic Resume on.
- After Eject the disk leaves the Mac, but the mini stays on its USB
  screen until unplugged: Rockbox's USB keypad mode (the wheel changes the
  Mac's volume) keeps it connected. Reconnecting asks nothing.
- In Apple's disk mode: "Connected", not "Connected by USB", and known by
  its volume. Its USB IDs weren't read.
- Not checked: playing the podcast episode; whether `iPod_Control` was
  left untouched.

The classic: none yet. See [DEVICE_CHECKS.md](../DEVICE_CHECKS.md) §27.
