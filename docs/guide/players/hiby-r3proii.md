# HiBy R3 Pro II

QueueSync knows the **HiBy R3 Pro II** on HiBy's own firmware. It syncs
**music**, **playlists** and **album covers** to the R3 Pro II's **microSD
card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the R3 Pro II comes from HiBy's user guide,
specifications, firmware notes and FAQ, not yet from a real R3 Pro II. It runs
on the same platform as the HiBy R1, so it syncs the way the R1 does on
HiBy's firmware.

---

## Before you start

The R3 Pro II keeps music only on its microSD card: put a card in before you
start, formatted exFAT or FAT32 (your Mac can't write NTFS). QueueSync recognizes it when you connect it.

It plays all five formats Apple's apps give (MP3, AAC, Apple Lossless,
WAV and AIFF). HiBy says its library holds about 5,800 songs.

HiBy's firmware plays audiobooks and podcast episodes as songs and doesn't
remember your place, so QueueSync doesn't sync them. It has no photo
viewer.

---

## Connect your player

1. Put a microSD card in your R3 Pro II, then turn it on.
2. On the R3 Pro II, choose **System › USB working mode › Device**, and set
   **USB device mode** to **Storage**.
3. Connect the R3 Pro II to your Mac with its USB-C cable.
4. If your Mac doesn't see the R3 Pro II, restart it and connect it again.

You can also put the card in a card reader, which is faster. Only take the
card out while the R3 Pro II is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
500-pixel `cover.jpg` in each album folder, and playlists in
**playlist_data**. It never changes anything outside those and its own
hidden **.queuesync** folder.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, the
folder HiBy's players use, with song paths relative to that folder, as on
the R1. HiBy's FAQ also says a playlist with relative paths should sit
beside its songs, so this isn't yet checked on an R3 Pro II. If a playlist
doesn't show, load it from the R3 Pro II's playlist screen.

---

## Update the library on your player

With **Music update mode** set to **Automatic**, the R3 Pro II updates its
library by itself once it's unplugged. HiBy says it starts on **Manual**. If new music doesn't appear,
open Music's settings and choose **Update database**.
