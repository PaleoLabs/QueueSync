# Sony Walkman E390 series

QueueSync knows Sony's small-screen Walkmans of the E390 series, on Sony's
own firmware: the **NW-E393**, **E394** and **E395**, and the **NW-E393L**
and **E394L** sold with headphones. It syncs **music** (MP3, AAC and WAV),
**album covers** inside your songs, and **photos** to the Walkman's
**built-in memory**; it has no card slot. Playlists, audiobooks and
podcasts aren't synced.

Sony's bigger Walkmans have their own pages: [Sony Walkman](sony-walkman.md)
(A30, A40 and A50 series, ZX300, WM1A and WM1Z) and
[Sony Android Walkman](sony-android.md).

What QueueSync knows comes from Sony's Help Guides, not yet from a real
Walkman. If something here is wrong on yours, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a guide.

---

## Before you start

QueueSync can't recognize the Walkman when you connect it, so the first
time, choose **Sony Walkman E390 series** under **Player** in the setup
window.

The Walkman plays **MP3**, **AAC** and **WAV**, not Apple Lossless, FLAC or
AIFF, and WAV only at CD quality (44.1 kHz, 16-bit). Sony allows MP3 and
AAC up to 48 kHz, but QueueSync keeps every song to 44.1 kHz, so it never
sends a WAV the Walkman can't play. Songs it can't play aren't copied; the
Music tab lists them under **can't be synced**. Turn on **Convert songs the
Walkman can't play** (its **General** tab) to send them as AAC instead.

Sony doesn't give a song limit, only how many fit: about 3,700 MP3s at
128 kbps on the 16 GB E395.

The Walkman shows **Playlists** made by Sony's own apps, but Sony's guide
doesn't name the file format or say where the files go, so QueueSync
doesn't sync playlists yet. Sony's guide describes no audiobook or podcast
section and no place kept in each book or episode, so those aren't synced
either.

In the Walkman's **Folder** list, folders and then songs are in name order.
Sony doesn't say what order songs in an album are in under **Album**.

---

## Album art

With **Add covers** on (the Walkman's **General** tab), QueueSync puts the
album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each song that has no art of its own. Songs with their own art are copied
as they are, and your Mac's files never change.

Sony's guide says covers may not show for songs copied from a Mac with the
Finder, and suggests adding the art in iTunes or Sony's Music Center, which
put it inside the songs, as QueueSync does. Whether that's enough on the
Walkman isn't checked yet.

---

## Photos

QueueSync puts photos in **PICTURE**, the folder Sony says to use, one
folder per album, beside any photos already there. Sony's guide says the
Walkman shows baseline JPEGs (`.jpg`) up to 2,048 × 2,048 pixels, in
landscape on its 128 × 160 screen, so QueueSync copies each photo as a
baseline JPEG of 320 × 256 at most. Photos you put in **PICTURE** or
**DCIM** yourself are never changed. Open them from the Walkman's
**Photos** menu.

---

## Connect your player

1. Connect the Walkman to your Mac with its USB cable. The Walkman shows
   **Connected USB** and can't be used while it's connected.
2. Your Mac shows one drive, **WALKMAN**, the Walkman's built-in memory.
   The first time, it can take a few minutes to appear.
3. When you're done, eject **WALKMAN** before you unplug the Walkman.

If your Mac doesn't show the Walkman, unplug it and connect it again. A
Walkman that hasn't been used for a long time may need to charge for about
10 minutes first.

For the **NW-E393L** and **E394L**, Sony's guide also mentions switching
the Walkman's file transfer mode when Sony's app doesn't see it. The steps
are on Sony's Music Center support site, not in the guide; if your Mac
doesn't show WALKMAN, that setting may be why.

QueueSync puts music in **MUSIC**, the folder Sony says to use, one folder
per artist and album, and photos in **PICTURE**, one folder per album.
The Walkman plays songs up to 8 folder levels deep, which QueueSync never
goes past. QueueSync never changes anything outside **MUSIC**, its own
albums in **PICTURE**, and its own **.queuesync** folder; leave that
folder, it's how QueueSync knows what it put there. Don't delete or rename the **PICTURE**
and **DCIM** folders, which hold the Walkman's photos.

---

## Update the library on your player

Unplug the Walkman when QueueSync is done. It updates its library by
itself. After a big sync, Sony says it can take more than a minute before
you can use the Walkman again.

---

## Card format

The Walkman has no card: this is about its built-in memory. QueueSync never
erases or formats it. If QueueSync says the Walkman's memory is in a format
the Walkman can't read, this is how to fix it.

**Formatting erases everything on the Walkman**, including Sony's sample
songs and the software installer it came with. Copy anything you want to
keep off it first.

**The maker's way.** On the Walkman, from the Home menu, choose **Settings ›
Common Settings › Reset/Format › Format › Yes**. Sony says never to format
the Walkman from a computer, and if you have, to format it again on the
Walkman.
