# TempoTec Variations V1

QueueSync knows the **TempoTec Variations V1** on TempoTec's own firmware.
It syncs **music**, **playlists** and **album covers** to the V1's **microSD
card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the V1 comes from TempoTec's product and
firmware pages and from reviews, not yet from a real V1: TempoTec has no
user manual online. The V1 runs HiBy's software, like the HiBy R1, so it
syncs the way the R1 does on HiBy's firmware.
If something here is wrong on your V1, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Before you start

The V1 keeps music only on its microSD card: put a card in before you
start, formatted exFAT or FAT32 (your Mac can't write NTFS). QueueSync
can't recognize the V1 when you connect it, so choose it in the setup
window the first time.

It plays MP3, AAC, WAV and AIFF, and FLAC. TempoTec's list of formats has
no Apple Lossless, so turn on **Convert songs the V1 can't play** to bring
your Apple Lossless songs: FLAC is chosen for you, which keeps them
lossless.

TempoTec publishes no manual for the V1, and its pages don't mention
audiobooks or podcasts, so QueueSync doesn't sync them. It has no photo
viewer.

---

## Connect your player

1. Put a microSD card in your V1, then turn it on.
2. On the V1, open System settings and set the USB mode to **Storage**
   (not Audio).
3. Connect the V1 to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the V1.

You can also put the card in a card reader, which is faster. Only take the
card out while the V1 is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
`cover.jpg` in each album folder, and playlists in **playlist_data**. It
never changes anything outside those and its own hidden **.queuesync**
folder.

---

## Album covers

A review found that covers larger than 350 pixels may not show on the V1,
so QueueSync makes its `cover.jpg` files 350 pixels. Covers show after the
V1 updates its library.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, with
song paths relative to that folder, as a review describes. This isn't yet
checked on a V1. If playlists don't show after the V1 updates its library,
open Playlists and choose **Load playlist**.

---

## Update the library on your player

If new music doesn't appear on the V1, open Music's settings and choose
**Update database**.

---

## Card format

QueueSync never erases or formats a card. If it says the V1's card is in a
format the V1 can't read, isn't on the partition scheme the V1 expects, or
leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** TempoTec doesn't say how to format the card, so use
Disk Utility on your Mac.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
