# Snowsky Echo Nano

QueueSync knows the **Snowsky Echo Nano** on its own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) to the Echo Nano's **microSD card**.
Its built-in memory, album covers, playlists, audiobooks and podcasts
aren't synced yet.

What QueueSync knows about the Echo Nano comes from FiiO's firmware notes,
specifications and FAQ (Snowsky is FiiO's brand) and reviews, not yet from
a real Echo Nano.

---

## Before you start

QueueSync syncs **only the card**: put a microSD card in before you start.
FiiO says the Echo Nano reads cards up to 256 GB, formatted FAT32 or
exFAT, not NTFS. QueueSync can't recognize the Echo Nano when you connect
it, so the first time, choose **Snowsky Echo Nano** under **Player** in
the setup window.

Songs in a format QueueSync doesn't send to the Echo Nano (Apple Lossless
and AIFF) aren't copied; the Music tab lists them under **can't be
synced**. Turn on **Convert songs the Echo Nano can't play** (its
**General** tab) to send them as FLAC instead: lossless, with their tags.
FLAC is chosen for you; AAC (smaller) is in the same menu.

The Echo Nano has a tiny 0.91-inch screen, and nothing FiiO publishes
says it shows album art, so QueueSync adds no covers. It reads M3U
playlists from firmware V2.0.0, but how they must be written isn't
documented, so QueueSync doesn't sync playlists yet. Snowsky doesn't
mention audiobooks or podcasts for the Echo Nano, so they aren't synced
either.

---

## Connect your player

1. Put a microSD card in your Echo Nano, then turn it on.
2. Connect the Echo Nano to your Mac with its USB-C cable. It must be in
   **USB data** mode, not **USB DAC**.
3. If your Mac shows two drives, the Echo Nano's built-in memory and the
   card, QueueSync uses the card.
4. When you're done, eject its drives before you unplug the Echo Nano.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Echo Nano, try another cable: a charge-only
cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names, so the Echo Nano plays an
album in order. It never changes anything outside **Music** and its own
hidden **.queuesync** folder. QueueSync also removes the hidden "._" files
macOS makes next to the files it copies.

---

## Update the library on your player

How the Echo Nano updates its library after a sync isn't documented. If
new music doesn't show, refresh its media library, or restart it.

---

## Card format

QueueSync never erases or formats a card. If it says the Echo Nano's card is in a
format the Echo Nano can't read, isn't on the partition scheme the Echo Nano
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way: on the player.** Choose *System Settings › Format TF
card*, as FiiO's FAQ names it. Don't choose *Format Disk*: that one
formats the Echo Nano's internal memory, not the card.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
