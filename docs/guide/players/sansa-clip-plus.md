# SanDisk Sansa Clip+

QueueSync knows the **SanDisk Sansa Clip+** running **Rockbox**, the
open-source firmware. It syncs music, playlists, audiobooks and podcasts.
The Clip+'s small screen can't show album covers, so they aren't synced.
QueueSync doesn't install or update Rockbox: install it with Rockbox's own
installer first. SanDisk's original firmware isn't supported.

What QueueSync knows about the Clip+ comes from Rockbox's documentation
and source, not yet from a real Clip+.

---

## Connect your Clip+

1. Turn on your Clip+ (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows two disks: the Clip+'s **built-in memory** and its
   **microSD card** (if one is in). QueueSync can sync to both: see
   [A player with built-in memory and a card](../../USER_GUIDE.md#a-player-with-built-in-memory-and-a-card).

You can also put the Clip+'s microSD card in a card reader. Only take the
card out while the Clip+ is turned off. Rockbox reads **FAT32** (not
exFAT), on a Master Boot Record partition table; a card over 32 GB must be
reformatted as FAT32 first.

On the Clip+, the card's files are under `<microSD1>` in Rockbox's
file browser. QueueSync puts music in **Music**, playlists in
**Playlists**, audiobooks in **Audiobooks** and podcasts in **Podcasts**, on
each drive. It never changes Rockbox's own hidden `.rockbox` folder (themes,
settings, the database) or **Recordings**.

---

## Update the database on your Clip+

New music shows in Rockbox's **Files** straight away. To see it in
**Database** (by artist, album and so on), choose **Settings › General
Settings › Database › Update Now** after a sync, or turn on **Auto Update**
there once to update it each time the player starts. The first time, choose **Initialize Now** instead: Update Now
does nothing until the database exists. The Sync Complete window shows this step too.

Playlists are `.m3u8` files in **Playlists**: open one from **Files**.
There's nothing to import. Rockbox's playlist viewer lists songs by file
name ("02 Sledgehammer"). To see titles instead, try **Settings › General
Settings › Playlists › Playlist Viewer Settings › Track Display** (its
choices differ between Rockbox versions).

**Audiobooks and podcasts:** for the Clip+ to keep your place in each file,
turn on **Settings › General Settings › Automatic Resume**. To keep your
place when one file runs into the next, set **Resume on automatic track
change** to **In custom directories only** and enter the folders
(`/Audiobooks:/Podcasts`, and `/<microSD1>/Audiobooks:/<microSD1>/Podcasts`
for the card). Automatic Resume needs the database.

If something you chose for both drives shows twice, that's because the
Clip+ lists both drives in one library: choose it for one drive only.

---

## Card format

QueueSync never erases or formats a card. If it says the Clip+'s card is in a
format the Clip+ can't read, isn't on the partition scheme the Clip+
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first. Format only the **microSD card**, never the Clip+'s built-in memory:
Rockbox's own files (its hidden `.rockbox` folder) are there.

**The maker's way.** Rockbox has no format option. SanDisk's own
firmware has one, but we haven't read the Clip+'s manual, so we can't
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
