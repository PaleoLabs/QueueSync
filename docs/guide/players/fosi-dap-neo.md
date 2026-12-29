# Fosi Audio DAP Neo

QueueSync knows the **Fosi Audio DAP Neo** on its own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) and **album covers** inside your songs
to the DAP Neo's **microSD card**. Playlists, audiobooks, podcasts and
photos aren't synced.

What QueueSync knows about the DAP Neo comes from Fosi's support page
(guide, FAQ and firmware notes), Fosi's own tools and a study of its
firmware, not yet from a real DAP Neo.

---

## Before you start

The DAP Neo keeps your music on a **microSD card**. Its own small drive,
**DAP Sys**, is only for its firmware: Fosi says not to put music there.
QueueSync can't recognize the DAP Neo when you connect it, so the first
time, choose **Fosi Audio DAP Neo** under **Player** in the setup window.

Fosi asks for a card of **up to 256 GB**, formatted **FAT32**. If the card
is in another format, QueueSync says so (see **Card format** below).

Songs in a format QueueSync doesn't send to the DAP Neo (Apple Lossless
and AIFF, which aren't in Fosi's list) aren't copied; the Music tab lists
them under **can't be synced**. Turn on **Convert songs the DAP Neo can't
play** (its **General** tab) to send them as FLAC instead: lossless, with
their tags and cover. FLAC is chosen for you; AAC (smaller) is in the same
menu. The DAP Neo can't play FLAC files made with very large blocks; Fosi's
own tool re-encodes those. QueueSync's FLAC copies are expected to play,
but no one has checked on a DAP Neo yet.

The DAP Neo reads **no playlist files**: it has four playlists of its own,
which you fill from the playback screen, so QueueSync doesn't sync
playlists. Fosi's manual doesn't mention audiobooks or podcasts (its
e-book screen is for text), so they aren't synced either.

---

## Album art

The DAP Neo shows album art by default, from inside your song files. With
**Add covers** on (the DAP Neo's **General** tab), QueueSync puts the
album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each song that has no art of its own. Songs with their own art are copied
as they are, and your Mac's files never change. How large a picture the
DAP Neo shows isn't documented: if a song with very large art of its own
shows none, Fosi's web **Album Art Editor** can make its cover smaller.

---

## Connect your player

1. Put a microSD card in your DAP Neo, then turn it on.
2. Connect the DAP Neo to your Mac with its USB-C cable. In the **USB
   Connection** menu on the DAP Neo, choose **USB Data Copy**, not **USB
   Audio DAC**.
3. Your Mac shows two drives: **DAP Sys**, the player's system drive, and
   the card. QueueSync uses the card; never put music on DAP Sys.
4. When you're done, eject both drives before you unplug the DAP Neo.

You can also put the card in a card reader. When you put it back in the
DAP Neo, it offers to update its library: choose yes.

If your Mac doesn't show the DAP Neo, unplug it and choose **USB Data
Copy** when you plug it in again, or try another cable: a charge-only
cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names ("01 Title"), so an album
plays in order in the DAP Neo's **Folders** view. **All Songs** lists
songs by title. QueueSync never changes anything outside **Music** and its
own **.queuesync** folder; leave that folder, it's how QueueSync knows
what it put on the card.

---

## Update the library on your player

After you eject, the DAP Neo goes back to its main menu and updates its
library by itself. If new music doesn't appear, choose **System Settings ›
Update Media Library**, or take the card out and put it back.

With more than 20,000 songs, the DAP Neo splits them over **Media
Library 1, 2 and 3** (firmware V1.5.5 or later); choose one in **System
Settings › Media Library Selection**.

---

## Card format

QueueSync never erases or formats a card. If it says the DAP Neo's card is
in a format the DAP Neo can't read, isn't on the partition scheme the DAP
Neo expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** On the DAP Neo, choose **Format TF Card** in its
settings, as Fosi's guide says for a card it can't read.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
