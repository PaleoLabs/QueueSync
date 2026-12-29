# Snowsky Disc

QueueSync knows the **Snowsky Disc** on its own firmware. It syncs
**music** (all five formats Apple Music uses: MP3, AAC, Apple Lossless,
WAV and AIFF) to the Disc's **microSD card**, with a
cover picture in each album folder. Playlists, audiobooks and podcasts
aren't synced yet.

What QueueSync knows about the Disc comes from FiiO's specifications,
FAQ, firmware notes and quick start guide (Snowsky is FiiO's brand) and
users' reports, not yet from a real Disc.

---

## Before you start

The Disc plays music from its microSD card: put a card in before you
start. QueueSync can't recognize the Disc when you connect it, so the
first time, choose **Snowsky Disc** under **Player** in the setup window.

The Disc plays every format Apple Music gives, so songs are copied as
they are, without converting.

The Disc reads M3U playlists from firmware V2.40, but how they must be
written isn't documented, so QueueSync doesn't sync playlists yet.
Snowsky doesn't mention audiobooks or podcasts for the Disc, so they
aren't synced either.

---

## Album art

The Disc shows the album art inside your song files, and from firmware
V2.57 it also reads cover pictures next to them (FiiO: JPG, at most
1.35 MB). QueueSync puts a
600-pixel **folder.jpg** in each album folder, so albums whose songs have
no art of their own get a cover too. The file name comes from another
sync app, not from FiiO: if the Disc ignores it, the art inside the songs
still shows.

---

## Connect your player

1. Put a microSD card in your Disc, then turn it on.
2. On the Disc, go to **Settings → Working Mode** and choose **Storage
   Mode**.
3. Connect the Disc to your Mac with its USB-C cable. Your Mac shows the
   card as a drive; if it shows two, QueueSync uses the card.
4. When you're done, eject the card, swipe right on the Disc's screen to
   leave Storage Mode, then unplug it.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Disc, check that it's in **Storage Mode**
(older firmware may not have it: update the Disc), and try another
cable: a charge-only cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names. It never changes anything
outside **Music** and its own hidden **.queuesync** folder, and leaves the
**Playlists** folder alone, which the Disc may use for its own
playlists. QueueSync also removes the hidden "._" files macOS makes next
to the files it copies.

---

## Update the library on your player

The Disc scans the card by itself when you put it in. If new music
doesn't show after a sync, go to **Settings → Update Music Library** and
choose **Update Now**; you can also set it to update by itself.

---

## Card format

QueueSync never erases or formats a card. If it says the Disc's card is in a
format the Disc can't read, isn't on the partition scheme the Disc
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** FiiO's FAQ mentions formatting on the player
(afterwards the drive's name is back to the default until a restart) but
doesn't name the menu item. If the Disc's settings have one, use it.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
