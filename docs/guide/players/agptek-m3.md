# AGPTEK M3

QueueSync knows the **AGPTEK M3** on its own firmware. It syncs
**music** (MP3, FLAC and WAV) to the M3's **microSD card**. Its built-in
memory, album covers, playlists, audiobooks, podcasts and photos aren't
synced yet.

The M3 is one of the low-cost MP3 players built on the same Actions
chips and firmware (QueueSync also knows the
[AiMoonsa B27](aimoonsa-b27.md), [AGPTEK M3](agptek-m3.md) and
[Ruizu X02](ruizu-x02.md)). What QueueSync knows about the M3 comes from
AGPTEK's M3/M13 manual and what these players share, not yet from a real M3.
If something here is wrong on your M3, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Before you start

QueueSync syncs **only the card**: put a microSD card in before you start.
The M3 has built-in memory and a microSD card slot; on the player, **Local folder** and **Card folder** show each. QueueSync can't recognize the M3 when you connect it, so
the first time, choose **AGPTEK M3** under **Player** in the setup
window.

AGPTEK's manual lists MP3, WMA, OGG, APE, FLAC, WAV and AAC-LC, but doesn't say it plays AAC in the `.m4a` files Apple Music gives, so QueueSync doesn't send AAC yet. Songs from Apple Music are AAC or Apple Lossless, so
they aren't copied as they are; the Music tab lists them under **can't be
synced**. Turn on **Convert songs the M3 can't play** (its **General**
tab) to send them as **MP3 at 256 kbps**, chosen for you because the M3
plays MP3 but not AAC: small files with their tags and cover. FLAC
(lossless, larger) is in the same menu.

The M3's manual doesn't mention album art, so QueueSync adds no covers.
It makes playlists only on the player, not from M3U files, so QueueSync
doesn't sync playlists. Its manual doesn't mention audiobooks or
podcasts, so they aren't synced either.

---

## Connect your player

1. Put a microSD card in your M3, then turn it on.
2. Connect the M3 to your Mac with its USB cable. If it asks, choose
   **Charge & Transfer**.
3. If your Mac shows two drives, the M3's built-in memory and the card,
   QueueSync uses the card.
4. When you're done, eject its drives before you unplug the M3.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the M3, try another cable: a charge-only cable
won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names. These players sort songs
by name, so an album plays in order. QueueSync never changes anything
outside **Music** and its own hidden **.queuesync** folder. It also
removes the hidden "._" files macOS makes next to the files it copies.

---

## Update the library on your player

After a sync, choose **Music → Update Playlist** on the M3, or new songs may not
show.

---

## Card format

QueueSync never erases or formats a card. If it says the M3's card is in a
format the M3 can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way: on the player.** The M3's manual doesn't say how to
format the card on the player. A **Format** setting on it may format the
built-in memory instead, so don't use it for the card.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
