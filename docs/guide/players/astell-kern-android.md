# Astell & Kern Android player

QueueSync knows **Astell & Kern's Android players**:

- **A&ultima:** SP1000, SP1000M, SP2000, SP2000T, SP3000, SP3000M, SP3000T,
  SP4000 and SP4000T
- **A&futura:** SE100, SE180, SE200, SE300 and SA700
- **A&norma:** SR15, SR25, SR25 MKII and SR35
- **KANN:** KANN, KANN CUBE, KANN ALPHA, KANN MAX and KANN ULTRA
- **PD:** PD5, PD10 and PD20

It syncs **music** and **album covers** to the **microSD card**, in a card
reader. Playlists, audiobooks, podcasts and photos aren't synced. The AK100,
AK120 and AK Jr aren't Android, so this page isn't for them.

This comes from Astell & Kern's manuals and from owners, and none of it from
a real player yet. If something here is wrong on your player, please say so
on the player list's page on GitHub, with what you saw: a real player's
report counts for more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your Astell & Kern and take out its microSD card. To take it out
   with the player on, choose **Safely remove SD card** in the notification
   bar first.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Astell & Kern Android player** under **Player**.
4. When you're done, eject the card before you put it back in your Astell &
   Kern.

The first **KANN** also has a full-size SD slot; a card for that works the
same way.

If macOS says it can't read the card, **don't initialize it**: that erases
it ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with the
covers inside the songs. It leaves Android's own folders alone. Covers may
not show for WAV and AIFF songs.

---

## What isn't synced

- **Playlists.** Astell & Kern's manuals only cover playlists made on the
  player. Owners have loaded `.m3u` files from a computer, but disagree on
  where to put them and how to list the songs, so QueueSync doesn't make
  them yet.
- **Audiobooks and podcasts.** QueueSync found no mention of them from
  Astell & Kern.

---

## Update the library on your player

After a sync, put the card back and turn the player on. Owners say it looks
for new songs by itself, which can take a while on a full card.

If new music doesn't appear, open **Settings**, then **System Reset**, and
choose **Initialize Media Scan**. Choose only that: **Settings Reset** and
**Factory Data Reset** are beside it, and a factory reset erases the
player. Astell & Kern doesn't say whether the scan keeps playlists you made
on the player.

On the first **KANN**, it's **System Restore › Database Initialization**; on
an **SP1000**, **System Restore › DB Restore**.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format your player can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

Astell & Kern recommends **FAT32**. Its manuals don't mention ExFAT. A FAT32
card can't hold a file of 4 GB or more.

**The player's way.** The KANN ULTRA and SP1000 manuals say the player can
format a card; on the SP1000, it's under **Settings › System Information**.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)**, which is FAT32, and
   Scheme **Master Boot Record**, then click **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
