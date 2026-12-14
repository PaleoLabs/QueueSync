# SanDisk Clip Sport Plus

QueueSync knows SanDisk's **Clip Sport Plus** on SanDisk's own firmware. It
syncs **music** (MP3, AAC, FLAC and WAV), **album covers** inside your
songs, **audiobooks** and **podcasts** to the Clip Sport Plus's **built-in
memory**; it has no card slot. Playlists and photos aren't synced.

SanDisk's other stock-firmware Clips have their own pages:
[SanDisk Clip Sport](sandisk-clip-sport.md) and
[SanDisk Clip Jam](sandisk-clip-jam.md). The Clip+ and Clip Zip on Rockbox
are [SanDisk Sansa Clip+](sansa-clip-plus.md) and
[SanDisk Sansa Clip Zip](sansa-clip-zip.md).

What QueueSync knows comes from SanDisk's manual, support pages and owners'
reports on SanDisk's forum, not yet from a real Clip Sport Plus. If
something here is wrong on yours, please say so on the player list's page
on GitHub, with what you saw: a real player's report counts for more than a
manual.

---

## Before you start

QueueSync can't recognize the Clip Sport Plus when you connect it, so the
first time, choose **SanDisk Clip Sport Plus** under **Player** in the setup
window.

SanDisk lists **MP3**, **AAC**, **FLAC** (16-bit) and **WAV**, not Apple
Lossless or AIFF. Songs it can't play aren't copied; the Music tab lists
them under **can't be synced**. Turn on **Convert songs the Clip Sport Plus
can't play** (its **General** tab) to send them as FLAC instead, at 16-bit.
This list comes from a SanDisk help page seen only as a search result,
since the Clip Sport Plus manual lists no formats, so the Music tab says
it's untested.

SanDisk says AAC files play only **up to about 15 minutes** long. QueueSync
warns about audiobook files longer than that; a long AAC song or podcast
episode may be skipped by the player too.

SanDisk's manual says playlist files must sit in the same folder as their
songs, which isn't how QueueSync lays out music, so playlists aren't synced
yet. The Clip Sport Plus has no photo viewer.

The manual advises song names of 16 characters or fewer, or tags, for the
right order. QueueSync's songs have tags.

---

## Audiobooks and podcasts

QueueSync puts audiobooks in **Audiobooks** and podcasts in **Podcasts**,
one folder per book or show, the folders SanDisk's manual and owners name.
Play them from **Books** on the Clip Sport Plus: it keeps your place in each
file there, writing a small `.pos` file beside it. It doesn't keep your
place when you play them from **Folders**.

---

## Album art

With **Add covers** on (the Clip Sport Plus's **General** tab), QueueSync
puts the album's cover from Apple Music, as a 400-pixel JPEG, inside the
copy of each song that has no art of its own. SanDisk's limit is 480 × 480
and 450 KB. Songs with their own art are copied as they are, and your Mac's
files never change.

---

## Connect your player

1. Connect the Clip Sport Plus to your Mac with its USB cable.
2. Your Mac shows one drive, **SPORT PLUS**, the Clip Sport Plus's built-in
   memory.
3. When you're done, eject **SPORT PLUS** before you unplug the Clip Sport
   Plus.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music**, **Audiobooks**, **Podcasts** and
its own **.queuesync** folder; leave that folder, it's how QueueSync knows
what it put there. It never touches **Audible**, where Audible books go, or
**Playlists**.

---

## Update the library on your player

Eject **SPORT PLUS** and unplug the Clip Sport Plus when QueueSync is done.
SanDisk's manual doesn't describe a library update step. Find audiobooks
and podcasts under **Books**.

---

## Card format

The Clip Sport Plus has no card: this is about its built-in memory.
QueueSync never erases or formats it. If QueueSync says the Clip Sport
Plus's memory is in a format it can't read, this is how to fix it.

**Formatting erases everything on the Clip Sport Plus.** Copy anything you
want to keep off it first.

**The maker's way.** On the Clip Sport Plus, choose **Settings › System
Settings › Format** (the manual's Settings chapter) and confirm.
