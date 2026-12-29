# Cowon Plenue D2

QueueSync knows Cowon's **Plenue D2** on Cowon's own firmware. It syncs
**music** (MP3, AAC, Apple Lossless, FLAC, WAV and AIFF) and **album covers**
inside your songs to the Plenue D2's **built-in memory** and its
**microSD card**, each set up as its own drive. Playlists, audiobooks,
podcasts and photos aren't synced.

What QueueSync knows comes from Cowon's manual, owners' reports and
reviews, not yet from a real Plenue D2. Cowon no longer sells it and its
support pages are gone. If something here is wrong on yours, please say so
on the player list's page on GitHub, with what you saw: a real player's
report counts for more than a manual.

---

## Before you start

QueueSync can't recognize the Plenue D2 when you connect it, so the first
time, choose **Cowon Plenue D2** under **Player** in the setup window. When
both drives show up, the setup window asks which one is the built-in
memory and which is the card.

Cowon's manual lists **MP3**, **Apple Lossless**, **FLAC**, **WAV** and
**AIFF**, but not AAC. A review, an owner and a retailer say AAC plays
anyway, so QueueSync copies AAC songs as they are. That's untested: the
Plenue D2's Music tab says so. If your AAC songs don't play, please say so
on the player list's page on GitHub.

Cowon's manual limits how much each drive can list: **8,000 files** and
4,000 folders on the built-in memory, **16,000 files** and 8,000 folders on
the card. Cowon also says to keep about 100 MB free on the built-in memory,
which QueueSync does.

Cowon calls its playlist file support partial and unofficial: owners say
an `.m3u` file works only when its songs sit in the playlist's own folder,
so QueueSync doesn't sync playlists. Cowon's manual doesn't mention
audiobooks or podcasts, so they aren't synced either. Cowon's manual
describes no picture viewer.

---

## Album art

With **Add covers** on (the Plenue D2's **General** tab), QueueSync puts
the album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each song that has no art of its own. Songs with their own art are copied
as they are, and your Mac's files never change.

Cowon doesn't document covers. Owners say art inside the songs shows, and
advise keeping it under 800 pixels and 500 KB, which QueueSync's covers
are. Some owners say a cover picture in the album folder works too; others
say it doesn't, so QueueSync doesn't rely on one. Because only a blog and
owners describe covers, the General tab's **Covers** says they're
untested.

---

## Connect your player

1. Put the microSD card in your Plenue D2 before you connect it, or your
   Mac won't see the card.
2. Connect the Plenue D2 to your Mac with its micro-USB cable and turn it
   on. It shows the connection picture on its screen.
3. Your Mac shows two drives: the Plenue D2's built-in memory and its
   card. QueueSync can sync to both.
4. When you're done, eject both drives before you unplug the Plenue D2.
   Cowon's manual says to eject it on a Mac.

You can also put the card in a card reader. Turn the Plenue D2 off before
you take the card out; it updates its library when the card goes back in.

QueueSync puts music in **Music**, one folder per artist and album, on each
drive. It never changes anything outside **Music** and its own
**.queuesync** folder; leave that folder, it's how QueueSync knows what it
put there. Don't delete or rename the **System** folder on the built-in
memory, which holds the Plenue D2's own files.

---

## Update the library on your player

Eject both drives and unplug the Plenue D2 when QueueSync is done. Cowon's
manual doesn't say whether it updates its library by itself. If new music
doesn't appear, choose **Settings › System › Database update**.

---

## Card format

QueueSync never erases or formats your card. If QueueSync says the
card is in a format the Plenue D2 can't read, this is how to fix it.

Cowon's manual says cards of **64 GB or more** must be formatted **FAT32**,
with a 32 KB or larger allocation unit, using a FAT32 formatting tool.
Owners say the Plenue D2 doesn't read exFAT.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** Cowon's manual names a Windows FAT32 formatting tool
(such as guiformat) for large cards; it doesn't describe formatting on the
player. **On a Mac:** Put the card in a card reader first: some players
can't read a card that was erased through their cable. In Disk Utility,
erase the card as **MS-DOS (FAT)**
with the **Master Boot Record** scheme. Disk Utility picks its own
allocation unit size, which may be smaller than the 32 KB Cowon
recommends.
