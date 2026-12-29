# TempoTec V3 Blaze

QueueSync knows the **TempoTec V3 Blaze** on TempoTec's own firmware. It
syncs **music**, **playlists** and **album covers** to the V3 Blaze's
**microSD card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the V3 Blaze comes from TempoTec's product and
firmware pages, reviews and owners of the V3 it replaced, not yet from a
real V3 Blaze: TempoTec has no user manual online. TempoTec says it runs
on the HiBy R1's platform, so it syncs the way the R1 does on HiBy's
firmware.
If something here is wrong on your V3 Blaze, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Before you start

The V3 Blaze keeps music only on its microSD card: put a card in before
you start, formatted exFAT or FAT32 (your Mac can't write NTFS).
QueueSync can't recognize the V3 Blaze when you connect it, so choose it
in the setup window the first time.

TempoTec lists only the V3 Blaze's sample rates, not its formats. Like the
V3 and HiBy's players on the same platform, it's expected to play all five
formats Apple's apps give (MP3, AAC, Apple Lossless, WAV and AIFF), and
FLAC.

TempoTec publishes no manual for the V3 Blaze, and its pages don't
mention audiobooks or podcasts, so QueueSync doesn't sync them. It has no
photo viewer.

---

## Connect your player

1. Put a microSD card in your V3 Blaze, then turn it on.
2. On the V3 Blaze, choose **System › USB working mode › Device**, then
   **System › USB device mode › Storage** (not Audio).
3. Connect the V3 Blaze to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the V3 Blaze.

You can also put the card in a card reader, which is faster. Only take the
card out while the V3 Blaze is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
500-pixel `cover.jpg` in each album folder, and playlists in
**playlist_data**. It never changes anything outside those and its own
hidden **.queuesync** folder.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, with
song paths relative to that folder, as on HiBy's players. V3 owners keep
playlists in the same folder. This isn't yet checked on a V3 Blaze. If
playlists don't show after the V3 Blaze updates its library, open
Playlists and choose **Load playlist**.

---

## Update the library on your player

If new music doesn't appear on the V3 Blaze, open Music's settings and
choose **Update database**.

---

## Card format

QueueSync never erases or formats a card. If it says the V3 Blaze's card is
in a format the V3 Blaze can't read, isn't on the partition scheme the
V3 Blaze expects, or leaves part of the card unused, this is how to fix it.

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
