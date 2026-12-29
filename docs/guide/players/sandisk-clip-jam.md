# SanDisk Clip Jam

QueueSync knows SanDisk's **Clip Jam** on SanDisk's own firmware. It syncs
**music** (MP3 and AAC) and **podcasts** to the Clip Jam's **built-in
memory** and its **microSD card**, each set up as its own drive.
Playlists, album covers, audiobooks and photos aren't synced.

SanDisk's other stock-firmware Clips have their own pages:
[SanDisk Clip Sport Plus](sandisk-clip-sport-plus.md) and
[SanDisk Clip Sport](sandisk-clip-sport.md).

What QueueSync knows comes from the pages of SanDisk's manual that could be
read and owners' reports on SanDisk's forum, not yet from a real Clip Jam.
If something here is wrong on yours, please say so on the player list's
page on GitHub, with what you saw: a real player's report counts for more
than a manual.

---

## Before you start

QueueSync can't recognize the Clip Jam when you connect it, so the first
time, choose **SanDisk Clip Jam** under **Player** in the setup window. The
built-in memory, **CLIP JAM**, is known by its name; the card is set up as
the Clip Jam's card.

SanDisk's manual lists **MP3** and **AAC** (and WMA), not FLAC, WAV, Apple
Lossless or AIFF. Songs it can't play aren't copied; the Music tab lists
them under **can't be synced**. Turn on **Convert songs the Clip Jam can't
play** (its **General** tab) to send them as AAC instead.

SanDisk's manual says the **Audiobooks** menu plays only Audible books, so
QueueSync doesn't sync audiobooks. Playlist
files must sit in the same folder as their songs, which isn't how QueueSync
lays out music, so playlists aren't synced yet. The pages of the manual
that could be read don't mention album art, so QueueSync doesn't add
covers; songs keep any art of their own. The Clip Jam has no photo viewer.

The card can be microSDHC up to 32 GB (SanDisk).

---

## Connect your player

1. Put the microSD card in your Clip Jam before you connect it, if you use
   one.
2. Connect the Clip Jam to your Mac with its USB cable.
3. Your Mac shows **CLIP JAM**, the built-in memory, and a second drive
   named after the card. QueueSync can sync to both.
4. When you're done, eject both drives before you unplug the Clip Jam.

You can also put the card in a card reader. Turn the Clip Jam off before
you take the card out.

QueueSync puts music in **Music**, one folder per artist and album, on each
drive. It never changes anything outside **Music**, **Podcasts** and its
own **.queuesync** folder; leave that folder, it's how QueueSync knows what
it put there. It never touches **Audible**, **Audiobooks** or
**Playlists**.

---

## Podcasts

QueueSync puts podcasts in **Podcasts**, one folder per show. Find them
under **Books › Podcasts** on the Clip Jam, newest first. SanDisk's manual
says it saves your place in each episode in a small `.pos` file, but
owners on SanDisk's forum say it doesn't always keep their place.

SanDisk's manual describes podcasts on the Clip Jam, but the **Podcasts**
folder name comes from SanDisk's other Clips, so the Podcasts tab says
it's untested.

---

## Update the library on your player

Eject both drives and unplug the Clip Jam when QueueSync is done. SanDisk's
manual doesn't say how the Clip Jam picks up new songs; if they don't
appear, turn it off and on again.

---

## Card format

QueueSync never erases or formats your card or the Clip Jam's memory. If
QueueSync says one is in a format the Clip Jam can't read, this is how to
fix it.

**Formatting erases everything on it.** Copy anything you want to keep off
it first.

**The maker's way.** Format it on the Clip Jam: choose **Settings › System
Settings › Format** and confirm. **On a Mac:** Put the card in a card
reader first: some players can't read a card that was erased through their
cable. In Disk Utility, erase the card as **MS-DOS (FAT)** with the
**Master Boot Record** scheme.
