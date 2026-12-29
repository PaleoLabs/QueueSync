# Snowsky Echo Mini

QueueSync knows the **Snowsky Echo Mini** on its own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) and **album covers** inside your songs to
the Echo Mini's **microSD card**. Its
built-in memory, playlists, audiobooks and podcasts aren't synced yet.

What QueueSync knows about the Echo Mini comes from FiiO's specifications,
FAQ, firmware notes
and quick start guide (Snowsky is FiiO's brand) and users' reports, not
yet from a real Echo Mini.

---

## Before you start

The Echo Mini has built-in memory and a microSD card slot. For now
QueueSync syncs **only the card**: put a card in before you start.
QueueSync can't recognize the Echo Mini when you connect it, so the first
time, choose **Snowsky Echo Mini** under **Player** in the setup window.

Songs in a format QueueSync doesn't send to the Echo Mini (Apple Lossless
and AIFF) aren't copied; the Music tab lists them under **can't be
synced**.
Turn on **Convert songs the Echo Mini can't play** (its **General** tab) to
send them as FLAC instead: lossless, with their tags and cover. FLAC is
chosen for you; AAC (smaller) is in the same menu.

The Echo Mini reads M3U playlists from firmware V4.0.0, but how they must
be written isn't documented, so QueueSync doesn't sync playlists yet.
Snowsky doesn't mention audiobooks or podcasts for the Echo Mini, so they
aren't synced either.

---

## Album art

The Echo Mini shows only the album art inside your song files. With
**Add covers** on (the Echo Mini's **General** tab), QueueSync puts the
album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each AAC (`.m4a`) or MP3 song that has no art of its own. Songs with their own
art are copied as they are, and your Mac's files never change. Users
report that it shows only **square JPEG** art, 500 or 600 pixels wide, so
an album whose cover isn't square may show none. If a song shows no art, or
"unknown" artist and album, save the song's tags with **ID3v2.3** in a
tag editor and remove extra items such as GEOB and PRIV frames.

Covers show only with cover display turned on in the Echo Mini's
**Music settings** (firmware 1.4.0 or later), as FiiO's FAQ says.

---

## Connect your player

1. Put a microSD card in your Echo Mini, then turn it on.
2. Connect the Echo Mini to your Mac with its USB-C cable. When it asks,
   choose **data transfer**, not **USB DAC**.
3. Your Mac shows two drives: the Echo Mini's built-in memory and the
   card. QueueSync uses the card.
4. When you're done, eject both drives before you unplug the Echo Mini.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Echo Mini, unplug it and choose **data
transfer** when you plug it in again, or try another cable: a
charge-only cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names, so the Echo Mini plays an
album in order. It never changes anything outside **Music** and its own
**.queuesync** folder. The Echo Mini's file browser shows hidden files,
so you'll see **.queuesync** there: leave it, it's how QueueSync knows
what it put on the card.

QueueSync also removes the hidden "._" files macOS makes next to the
files it copies. Users report they can stop the Echo Mini's library scan.

---

## Update the library on your player

The Echo Mini doesn't update its library by itself. After a sync, open
**File Browser** on the Echo Mini and refresh the media library. It can
take from 30 seconds to a few minutes.

---

## Card format

QueueSync never erases or formats a card. If it says the Echo Mini's card is in a
format the Echo Mini can't read, isn't on the partition scheme the Echo Mini
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** FiiO's FAQ mentions formatting on the player
(afterwards the drive's name is back to the default until a restart) but
doesn't name the menu item. If the Echo Mini's settings have one, use it.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
