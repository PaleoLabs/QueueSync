# HiBy R3 II (2025)

QueueSync knows the **HiBy R3 II (2025)** on HiBy's own firmware. It syncs
**music**, **playlists** and **album covers** to the R3 II's **microSD
card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the R3 II comes from HiBy's user guide,
specifications, firmware notes and FAQ, not yet from a real R3 II. It runs
on the same platform as the HiBy R1, so it syncs the way the R1 does on
HiBy's firmware.

This page is only for the **2025** R3 II. HiBy also sold an R3 II in 2023
on an older platform, with its own firmware; QueueSync doesn't know that
one yet.

---

## Before you start

The R3 II keeps music only on its microSD card: put a card in before you
start, formatted exFAT or FAT32 (your Mac can't write NTFS). QueueSync can't recognize the R3 II when you connect it, so the first time, choose **HiBy R3 II (2025)** under **Player** in the setup window.

It plays all five formats Apple's apps give (MP3, AAC, Apple Lossless,
WAV and AIFF), and FLAC. HiBy says its library holds about 5,800 songs.

HiBy doesn't mention audiobooks or podcasts for the R3 II, so QueueSync
doesn't sync them. It has no photo viewer.

---

## Connect your player

1. Put a microSD card in your R3 II, then turn it on.
2. On the R3 II, choose **System › USB working mode › Device**. Your Mac
   can only use it on HiBy firmware 1.1 or later.
3. Connect the R3 II to your Mac with its USB-C cable.
4. If your Mac doesn't see the R3 II, restart it and connect it again.

You can also put the card in a card reader, which is faster. Only take the
card out while the R3 II is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
500-pixel `cover.jpg` in each album folder, and playlists in
**playlist_data**. It never changes anything outside those and its own
hidden **.queuesync** folder.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, the
folder HiBy's players use, with song paths relative to that folder, as on
the R1. HiBy's FAQ also says a playlist with relative paths should sit
beside its songs, so this isn't yet checked on an R3 II. If a playlist
doesn't show, load it from the R3 II's playlist screen.

---

## Update the library on your player

With **Music update mode** set to **Automatic**, the R3 II updates its
library by itself once it's unplugged. If new music doesn't appear,
open Music's settings and choose **Update database**.

---

## Card format

QueueSync never erases or formats a card. If it says the R3 II's card is in a
format the R3 II can't read, isn't on the partition scheme the R3 II
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** HiBy's guide doesn't give a format option on the
R3 II: its USB guide formats the card as **exFAT** on a computer, which is
the Disk Utility step below.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
