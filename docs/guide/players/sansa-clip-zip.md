# SanDisk Sansa Clip Zip

QueueSync knows the **SanDisk Sansa Clip Zip** running **Rockbox**, the
open-source firmware. It syncs music, playlists, album covers, audiobooks,
podcasts and photos. QueueSync doesn't install or update Rockbox: install it with
Rockbox's own installer first. SanDisk's original firmware isn't supported.

What QueueSync knows about the Clip Zip comes from Rockbox's documentation
and source, not yet from a real Clip Zip. It works the same way as the
[Sansa Clip+](sansa-clip-plus.md), apart from album covers and photos,
which need the Clip Zip's colour screen.

---

## Connect your Clip Zip

1. Turn on your Clip Zip (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows two disks: the Clip Zip's **built-in memory** and its
   **microSD card** (if one is in). QueueSync can sync to both: see
   [A player with built-in memory and a card](../../USER_GUIDE.md#a-player-with-built-in-memory-and-a-card).

The card, its format and the folders QueueSync uses are as on the Clip+:
see [Connect your Clip+](sansa-clip-plus.md#connect-your-clip).

---

## Update the database on your Clip Zip

As on the Clip+: new music shows in **Files** straight away, and
**Settings › General Settings › Database › Update Now** (**Initialize Now**
the first time) brings it into **Database**. Or turn on **Auto Update** there
once to update it each time the player starts. For audiobooks and podcasts, turn on **Automatic Resume**:
see [Update the database on your Clip+](sansa-clip-plus.md#update-the-database-on-your-clip).

**Album covers** go beside the songs as `cover.jpg`, small enough for the
Clip Zip's 96-pixel screen. They show in Now Playing when your Rockbox
theme shows album art.

**Photos** go in **Photos**, one folder per album, each photo a JPEG
twice the size of the Clip Zip's 96 × 96 screen. Rockbox has no photo
library: open **Files › Photos**, choose an album, then a photo, and
Rockbox's image viewer shows it. In the viewer, the buttons go to the next
or previous photo in the album, and its menu starts a slideshow.

---

## Card format

QueueSync never erases or formats a card. If it says the Clip Zip's card is in a
format the Clip Zip can't read, isn't on the partition scheme the Clip Zip
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first. Format only the **microSD card**, never the Clip Zip's built-in memory:
Rockbox's own files (its hidden `.rockbox` folder) are there.

**The maker's way.** Rockbox has no format option. SanDisk's own
firmware has one, but we haven't read the Clip Zip's manual, so we can't
say where it is or which drive it formats.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
