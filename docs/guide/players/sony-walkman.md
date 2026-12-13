# Sony Walkman

QueueSync knows Sony's Walkmans from before Android, on Sony's own
firmware: the **NW-A35**, **A36HN** and **A37HN** (A30 series), the
**NW-A45**, **A46HN** and **A47** (A40 series), the **NW-A55**, **A56** and
**A57** (A50 series), the **NW-ZX300** and **ZX300A**, and the **NW-WM1A**
and **WM1Z**. It syncs **music** (MP3, AAC, Apple Lossless, FLAC, WAV and
AIFF), **playlists** and **album covers** inside your songs, to the
Walkman's **built-in memory**, its **microSD card**, or both. Audiobooks,
podcasts and photos aren't synced.

Sony's Android Walkmans (A100, A300, ZX500, ZX700, WM1AM2 and later) have
their own page: [Sony Android Walkman](sony-android.md). The small-screen
E390 series (NW-E393, E394, E395) has its own page too:
[Sony Walkman E390 series](sony-walkman-e390.md).

What QueueSync knows comes from Sony's Help Guides, not yet from a real
Walkman. If something here is wrong on yours, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a guide.

---

## Before you start

QueueSync can't recognize the Walkman when you connect it, so the first
time, choose **Sony Walkman** under **Player** in the setup window.

Sony says to format a microSD card **on the Walkman** before you use it,
and never to format the built-in memory from a computer. Up to **20,000
songs** in all, built-in memory and card together, are confirmed to work
(Sony's figure for the A40, A50 and ZX300).

Files of **4 GB or more** don't play; a song is never that big, but a long
recording can be.

Sony's guides describe no audiobook or podcast section and no place kept
in each book or episode, so those aren't synced. The
**LEARNING** folder (language study, on the A30, A40 and A50) is left
alone.

---

## Album art

With **Add covers** on (the Walkman's **General** tab), QueueSync puts the
album's cover from Apple Music, as a 600-pixel JPEG, inside the copy of
each song that has no art of its own. Songs with their own art are copied
as they are, and your Mac's files never change. Sony's support pages say
only JPEG art shows, and its guides say covers may not show for some file
formats.

The A50, ZX300 and WM1 can also show a picture file named after the album's
folder; QueueSync doesn't write those.

---

## Playlists (untested)

QueueSync puts your playlists **inside the MUSIC folder**, as `.m3u` files
whose song paths start from there (`Artist/Album/01 Song.m4a`), on each
drive you sync. A playlist only lists songs on its own drive: the Walkman
can't mix songs from the built-in memory and the card in one playlist, and
it plays at most 999 songs from one.

**Not yet confirmed on a Walkman.** Sony's guides say the Walkman reads
`.m3u` playlists, but not where the files go or how their song paths are
written. This layout is the one a WM1A owner reports works, after a
playlist in its own folder didn't. The Walkman's **Music** tab in
QueueSync says so too. If your playlists don't show, choose **Settings ›
Device Settings › Reset/Format › Rebuild Database** on the Walkman; if they
still don't, please say what you saw on GitHub.

A playlist you put in MUSIC yourself is left alone.

---

## Connect your player

1. Put the microSD card in your Walkman **before** you connect it, or your
   Mac won't see the card.
2. Connect the Walkman to your Mac with its USB cable. It goes into **USB
   Mass Storage** mode by itself.
3. Your Mac shows two drives: **WALKMAN**, the built-in memory, and the
   card, named after the card. QueueSync can sync to both: see
   [A player with built-in memory and a card](../../USER_GUIDE.md#a-player-with-built-in-memory-and-a-card).
4. When you're done, eject both drives before you unplug the Walkman.

If your Mac doesn't show the Walkman, someone may have chosen **Turn Off USB
Mass Storage** on it: choose **Settings › Device Settings › USB Connection
Settings › Turn On USB Mass Storage**. If only the card is missing, unplug
the Walkman, choose **Settings › Device Settings › Mount/Unmount SD Card**,
take the card out and put it back firmly, then connect again.

You can also put the card in a card reader. Choose **Mount/Unmount SD
Card** on the Walkman before you take the card out. Taking it out clears
the play queue and where you were in each song, and when it goes back in,
the Walkman updates its library, which can take 10 minutes or longer on a
full card.

QueueSync puts music in **MUSIC**, the folder Sony says to use, one folder
per artist and album, on each drive. QueueSync never changes anything
outside **MUSIC** and its own **.queuesync** folder; leave that folder, it's
how QueueSync knows what it put there. If something you chose for both
drives shows twice, that's because the Walkman lists both drives in one
library: choose it for one drive only.

---

## Update the library on your player

Unplug the Walkman when QueueSync is done. Sony's guides don't say how the
Walkman picks up new songs after a sync. If new music doesn't appear,
choose **Settings › Device Settings › Reset/Format › Rebuild Database**.
Rebuilding also clears the playback order and where you were in the
current song.

---

## Card format

QueueSync never erases or formats a card. If it says the Walkman's card is
in a format the Walkman can't read, isn't on the partition scheme the
Walkman expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** On the Walkman, choose **Settings › Device Settings ›
Reset/Format › Format SD Card**, as Sony's guide says for every new card.
Never format the Walkman's built-in memory from your Mac.
