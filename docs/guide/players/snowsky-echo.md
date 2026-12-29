# Snowsky Echo

QueueSync knows the **Snowsky Echo** on its own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) and **album covers** inside your songs to
the Echo's **microSD card**. Its built-in
memory, playlists, audiobooks and podcasts aren't synced yet.

What QueueSync knows about the Echo comes from FiiO's specifications,
FAQ, firmware notes and
quick start guide (Snowsky is FiiO's brand) and users' reports, not yet
from a real Echo.

---

## Before you start

The Echo has built-in memory and a microSD card slot. For now QueueSync
syncs **only the card**: put a card in before you start. QueueSync can't
recognize the Echo when you connect it, so the first time, choose
**Snowsky Echo** under **Player** in the setup window.

Songs in a format QueueSync doesn't send to the Echo (Apple Lossless and
AIFF) aren't copied; the Music tab lists them under **can't be synced**.
Turn on **Convert songs the Echo can't play** (its **General** tab) to
send them as FLAC instead: lossless, with their tags and cover. FLAC is
chosen for you; AAC (smaller) is in the same menu.

The Echo reads M3U playlists from firmware V2.0.0, but how they must be
written isn't documented, so QueueSync doesn't sync playlists yet.
Snowsky doesn't mention audiobooks or podcasts for the Echo (its Reading
menu is for text e-books), so they aren't synced either.

---

## Album art

The Echo shows only the album art inside your song files. With **Add
covers** on (the Echo's **General** tab), QueueSync puts the album's cover
from Apple Music, as a 600-pixel JPEG, inside the copy of each AAC
(`.m4a`) or MP3 song that has no art of its own. Songs with their own art
are copied as they are, and your Mac's files never change. Users report
that the Echo shows MP3 art only in tags saved as **ID3v2.3**, not
ID3v2.4. QueueSync writes the cover as ID3v2.3 for MP3s with no tag or an
old ID3v2.2 tag, but keeps an ID3v2.4 tag as it is: if such an MP3 shows
no art, save its tags as ID3v2.3 in a tag editor.

Covers show when the Echo's music screen uses the **Cover Art** style
(**Music settings → Music Interface**). FiiO says the Echo doesn't show
PNG artwork, so a song whose own art is a PNG shows none.

---

## Connect your player

1. Put a microSD card in your Echo, then turn it on.
2. Connect the Echo to your Mac with its USB-C cable. If it asks, choose
   **data transfer**, not **USB DAC**.
3. Your Mac shows two drives: the Echo's built-in memory and the card.
   QueueSync uses the card.
4. When you're done, eject both drives before you unplug the Echo.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Echo, try another cable: a charge-only cable
won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names, so the Echo plays an album
in order. It never changes anything outside **Music** and its own hidden
**.queuesync** folder. QueueSync also removes the hidden "._" files macOS
makes next to the files it copies.

---

## Update the library on your player

How the Echo updates its library after a sync isn't documented. If new
music doesn't show, refresh the media library from **File Browser**, or
restart the Echo.

---

## Card format

QueueSync never erases or formats a card. If it says the Echo's card is in a
format the Echo can't read, isn't on the partition scheme the Echo
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** FiiO's FAQ mentions formatting on the player
(afterwards the drive's name is back to the default until a restart) but
doesn't name the menu item. If the Echo's settings have one, use it.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
