# Rockbox on the HiFi Walker H2 and Surfans F20 (the AIGO Eros Q's hardware): research notes

Checked 2026-12-02 for the HiFi Walker H2 (#29) and Surfans F20 (#35). No
one on the project has one, so every fact here is 🔶 until a device check.
Facts come from Rockbox's source (GPL-2.0; we use facts, not code) at
https://github.com/Rockbox/rockbox, `master`, and HiFi Walker's own pages.

Rockbox was defined first (decided with Brian). The stock firmware is
defined too since 2026-12-07 (#54), with music only: see
[HIFIWALKER_H2_SURFANS_F20.md](HIFIWALKER_H2_SURFANS_F20.md). QueueSync
doesn't install or update Rockbox.

## One player, five names

- `utils/rbutilqt/rbutil.ini` lists the AIGO Eros Q, Eros K, AGPTek H3,
  HiFi Walker H2 and Surfans F20 as one player: "clones of aigoerosq ...
  identical build, different bootloaders". Every entry has
  `usbid=0xc5020023 ; shared across EROS Q / K series`.
- Two Rockbox ports: `aigoerosq` (hosted, on top of the stock Linux; its
  USB comes from the stock system, not Rockbox) and `erosqnative` (native,
  Rockbox's own USB stack). Rockbox Utility offers the native port for three
  hardware versions (hw1/hw2, hw3, hw4), each with H2 and F20 variants
  (hw4: H2 V1.9 to V2.3, F20 V3.4 to V3.5), and the user picks brand and version
  by hand (`manual/getting_started/installation.tex`).
- So QueueSync can't tell the five apart: one definition, named "HiFi
  Walker H2 / Surfans F20" (decided with Brian); the Help page names the
  others.

## USB identity

- `firmware/export/config/erosqnative.h`: `USB_VENDOR_ID 0xc502`,
  `USB_PRODUCT_ID 0x0023`, `HAVE_USBSTACK`. The hosted config
  (`aigoerosq.h`) gives the same pair for the stock system, so the stock
  firmware shows the same IDs.
- `firmware/usbstack/usb_core.c`: manufacturer `Rockbox.org`, product
  `Rockbox media player`. The definition needs the IDs **and** the
  manufacturer, so the stock firmware (and the hosted port) isn't taken
  for it. A model's definition beats "Other Rockbox player".

## One drive: the card, named "Internal Storage"

- `CONFIG_STORAGE STORAGE(0, SD)`, `HAVE_HOTSWAP_STORAGE_AS_MAIN`,
  `SDMMC_HOST_NUM_SD_CONTROLLERS 1`: the microSD slot is the only storage
  and Rockbox's main drive. No built-in memory to sync.
- `firmware/drivers/sd.c`: vendor `Rockbox`; with `STORAGE(0, SD)` drive 0
  is named `Internal Storage` and drive 1 `SD Card Slot`. So the card
  shows as "Internal Storage" on the Mac. One default drive, no `drives`.
- Rockbox and its bootloader are in the player's flash (`HAVE_BOOTDATA`,
  `bootloader.erosq` flashed by an update file), so the card holds no
  firmware: erasing it is safe (`keepsFirmwarePartition` stays off).
- File system: FAT32 only (`installation.tex`: exFAT and NTFS aren't
  supported; reformat with the stock firmware's *System Settings › Reset ›
  Format TF Card*). `HAVE_FAT16SUPPORT`. HiFi Walker's manual: firmware
  updates need FAT32 too.

## Screen, covers, features

- `LCD_WIDTH 320`, `LCD_HEIGHT 240`, `HAVE_ALBUMART`, `HAVE_JPEG`: covers
  at 240 px baseline JPEG, as on the iPod.
- Playlists, codecs, database, Automatic Resume, reserved folders: as on
  every Rockbox player (see [ROCKBOX.md](ROCKBOX.md) and
  [ROCKBOX_CLIP.md](ROCKBOX_CLIP.md)).

## Stock firmware (defined 2026-12-07, music only)

See [HIFIWALKER_H2_SURFANS_F20.md](HIFIWALKER_H2_SURFANS_F20.md),
"Definition". Earlier summary:

From HiFi Walker's transfer guide and manual: a drive only after *System
Setting › USB Mode › USB* (not DAC); `.m3u`/`.m3u8` playlists only in the
card's root; exFAT works; the library updates after a transfer. Still
unknown: path style, byte-order mark, covers, USB name.

## Sources

- Rockbox source: `firmware/export/config/erosqnative.h`, `aigoerosq.h`,
  `firmware/export/config.h`, `firmware/drivers/sd.c`,
  `firmware/usbstack/usb_core.c`, `usb_storage.c`, `tools/configure`,
  `utils/rbutilqt/rbutil.ini`, `manual/platform/erosqnative.tex`,
  `manual/getting_started/installation.tex`.
- HiFi Walker: [transfer guide](https://hifiwalker.com/blogs/hifi-walker-h2/transfer-music-to-hifi-walker-h2),
  [manual](https://manuals.plus/m/1115762e04a7c9c415e6ae4021afb975d12ce9beef2ebe13ddec829c40b6cf3b),
  [Rockbox guide](https://hifiwalker.com/blogs/hifi-walker-h2/hifi-walker-h2-rockbox-guide).

## Why the definition says what it does

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's. The HiFi Walker H2 and Surfans F20 (#29, #35) are both the AIGO Eros Q's
hardware, as are the Eros K and AGPTek H3: one Rockbox build
(`erosqnative`) and one USB ID for them all, so QueueSync can't tell them
apart and one definition covers them. The stock firmware is defined
(music only, #54). Rockbox facts shared with the other players are in
[ROCKBOX.md](ROCKBOX.md).

Sources (checked 2026-12-02): Rockbox's source
(https://github.com/Rockbox/rockbox), GPL-2.0 licensed: the `erosqnative`
config, USB storage, the SD driver's disk names, the manual's install
notes, and Rockbox Utility's player list (brands, hardware versions, USB
ID); we use facts, not code. HiFi Walker's transfer guide and manual (USB
Mode, FAT32). Nothing is checked on a device yet: no one on the project
has one.

- **`recognition.usbSignatures`:** Rockbox keeps the stock firmware's IDs
  (shared by every Eros Q type, Rockbox Utility says) but names itself
  "Rockbox.org". Both must match, so the stock firmware isn't taken for it.
- **`storage.fileSystems`:** Rockbox reads FAT32 only; many cards come as
  exFAT. Rockbox and its bootloader live in the player's own flash, so the
  card can be erased.
- **`storage.cardOnlyMusicScope`** whole card: the database scans
  everything from `/`.
- **No `storage.drives`:** the card is the only storage. Rockbox names it
  "Internal Storage" over USB all the same (drive 0 on an SD player,
  `sd.c`), so the disk model is no help: one default drive.
- **`albumCovers` (in the Rockbox firmware's `features` since #54, as stock has none):** 320 × 240 colour, album art on; 240 px is
  the screen's height, as on the iPod.
