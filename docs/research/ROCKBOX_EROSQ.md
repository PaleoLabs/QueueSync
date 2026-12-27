# Rockbox on the HiFi Walker H2 and Surfans F20 (the AIGO Eros Q's hardware): research notes

Checked 2026-12-02 for the HiFi Walker H2 (#29) and Surfans F20 (#35). No
one on the project has one, so every fact here is 🔶 until a device check.
Facts come from Rockbox's source (GPL-2.0; we use facts, not code) at
https://github.com/Rockbox/rockbox, `master`, and HiFi Walker's own pages.

Rockbox was defined first (decided by the maintainer). The stock firmware is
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
  Rockbox's own USB stack). Rockbox Utility's player list on `master`
  has the native port for three hardware versions (hw1/hw2, hw3, hw4),
  each with H2 and F20 variants (hw4: H2 V1.9 to V2.3, F20 V3.4 to V3.5),
  brand and version picked by hand. Rockbox's manual says Rockbox Utility
  doesn't support the native port and installs by hand (see "Rockbox
  manual" below); its hw4 list stops at F20 V3.4.
- So QueueSync can't tell the five apart: one definition, named "HiFi
  Walker H2 / Surfans F20" (decided by the maintainer); the Help page names the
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
- **Corrected 2026-12-07:** only the **bootloader** is in the player's
  flash (`HAVE_RB_BL_IN_FLASH`, flashed from an `update.upt` file).
  **Rockbox itself lives on the card**, in `.rockbox` (manual: "Rockbox
  itself is installed to the SD card"; repeat it for a new card). The card
  has no partition to keep (`keepsFirmwarePartition` stays off), but
  erasing it removes Rockbox until it's unzipped onto the card again.
  The erase advice gets no extra step for this; the Help page says it
  (the maintainer, 2026-12-07).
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

## Rockbox manual (read 2026-12-07)

`download.rockbox.org` now answers with a bot check, so the built PDF
couldn't be downloaded. Read instead: the manual's LaTeX source on
`master`, which the PDF is built from (`manual/platform/erosqnative.tex`,
`manual/getting_started/installation.tex`, `hibyos_nativeinstall.tex`,
`manual/appendix/album_art_info.tex`). The manual covers the native port
only.

- **Install by hand.** The built manual says Rockbox Utility doesn't
  support the player (an Eros Q paragraph about matching brand and
  version in Rockbox Utility sits inside a block the Eros Q build leaves
  out). Steps: find the hardware version in the stock firmware's
  *System Settings › About The Player › Version*; put that version's
  bootloader file on the card's root as `update.upt`; run *System Settings
  › Firmware Update* on the stock firmware; then unzip the `erosqnative`
  build onto the card. Updating Rockbox: unzip a newer build over it.
  Rockbox Utility's list on `master` does have the native port (method
  "file": it puts `update.upt` on the card), so the two disagree; the Help
  page now follows the manual.
- **Versions** (manual): hw1/hw2 = Eros Q V1.8–2.0, H2 V1.1–1.6 (V1.3 has
  its own file), F20 V2.2–2.7; hw3 = Eros Q V2.1, H2 V1.7–1.8, F20
  V3.0–3.3; hw4 = Eros Q V2.2, H2 V1.9–2.3, F20 V3.4. Newer firmware than
  listed may be new hardware: ask the maker first.
- **Rockbox lives on the card**, the bootloader in the player (corrected
  above). The Help page said the opposite; fixed.
- **FAT32 only**, no exFAT or NTFS. Format with the stock firmware's
  *System Settings › Reset › Format TF Card* (start the stock firmware by
  holding Play and Power while it's off); it wipes the card. Cards over
  32 GiB come exFAT on GPT. The manual names no partition scheme.
- **Bundled cards** are often poor; the manual advises a known brand.
- To reach the stock firmware (and its USB mode) once Rockbox is
  installed: hold Play and Power while the player is off.
- Album art order, codecs, database: as in [ROCKBOX.md](ROCKBOX.md).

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

- **`howToGetURL`:** Rockbox's wiki page for this hardware
  (https://www.rockbox.org/wiki/AIGOErosQK, read 2026-12-27), which
  rockbox.org's own list of ports links to for the H2 and F20. It lists both
  under "Also sold as", gives the bootloader file for each firmware version
  (H2 V1.0 to V2.4, F20 V2.2 to V3.6) and the steps, and names lookalikes
  that aren't supported (H2 Touch, H2 Mini, F20 Pro). A page to read, never a
  download.
- **`recognition.usbSignatures`:** Rockbox keeps the stock firmware's IDs
  (shared by every Eros Q type, Rockbox Utility says) but names itself
  "Rockbox.org". Both must match, so the stock firmware isn't taken for it.
- **`storage.fileSystems`:** Rockbox reads FAT32 only; many cards come as
  exFAT. The bootloader lives in the player's flash and the card has no
  firmware partition, so `keepsFirmwarePartition` is off; but Rockbox
  itself is on the card, so erasing it means putting Rockbox back.
- **`storage.cardOnlyMusicScope`** whole card: the database scans
  everything from `/`.
- **No `storage.drives`:** the card is the only storage. Rockbox names it
  "Internal Storage" over USB all the same (drive 0 on an SD player,
  `sd.c`), so the disk model is no help: one default drive.
- **`albumCovers` (in the Rockbox firmware's `features` since #54, as stock has none):** 320 × 240 colour, album art on; 240 px is
  the screen's height, as on the iPod.
