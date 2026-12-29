# Hidizs AP80 Pro-X

QueueSync knows the **Hidizs AP80 Pro-X** on Hidizs's own firmware. It
syncs **music**, **playlists** and **album covers** to the AP80 Pro-X's
**microSD card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the AP80 Pro-X comes from Hidizs's user manual,
specifications and blog, and from owners, not yet from a real AP80 Pro-X.
If something here is wrong on your AP80 Pro-X, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Before you start

The AP80 Pro-X keeps music only on its microSD card, up to 512 GB: put a
card in before you start, formatted exFAT or FAT32 (your Mac can't write
NTFS). QueueSync can't recognize the AP80 Pro-X when you connect it, so
choose it in the setup window the first time.

It plays all five formats Apple's apps give (MP3, AAC, Apple Lossless,
WAV and AIFF), and FLAC, as shops and reviewers list them; Hidizs's own
pages give only its sample rates.

Hidizs's manual doesn't mention audiobooks or podcasts (its e-book reader
is for text), so QueueSync doesn't sync them. It has no photo viewer.

---

## Connect your player

1. Put a microSD card in your AP80 Pro-X, then turn it on.
2. On the AP80 Pro-X, choose **System settings › USB mode › Storage**
   (not Audio).
3. Connect the AP80 Pro-X to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the AP80 Pro-X.

You can also put the card in a card reader, which is faster. Only take the
card out while the AP80 Pro-X is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
500-pixel `cover.jpg` in each album folder, and playlists in
**playlist_data**. It never changes anything outside those and its own
hidden **.queuesync** folder.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, the
folder Hidizs's blog names, with song paths starting `A:\`, as owners
write them (the AP80 Pro-X doesn't read `.m3u8`). This isn't yet checked
on an AP80 Pro-X. If playlists don't show, make one playlist on the
AP80 Pro-X first, then sync again and update its database.

---

## Update the library on your player

After a sync, open **Player** on the AP80 Pro-X, swipe in from the left
and choose **Update database**, or new music may not show.

---

## Card format

QueueSync never erases or formats a card. If it says the AP80 Pro-X's card
is in a format the AP80 Pro-X can't read, or leaves part of the card
unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** Hidizs's manual doesn't say how to format the card;
it asks for FAT32 only to update the firmware. Use Disk Utility on your
Mac.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
