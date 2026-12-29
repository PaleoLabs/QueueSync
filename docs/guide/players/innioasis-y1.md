# Innioasis Y1

QueueSync knows the **Innioasis Y1** on its own firmware. It syncs
**music** (MP3, AAC and FLAC), **audiobooks**, **podcasts**, **photos** and
**album covers** inside your songs. Playlists aren't synced yet: how the
Y1 reads them isn't known.

What QueueSync knows about the Y1 comes from Innioasis's documentation and
users' reports, not yet from a real Y1.

---

## Before you start

The Y1 keeps everything on a **microSD card inside its case**: there's no
slot, so you sync it over USB. QueueSync can't recognize the Y1 when you
connect it, so the first time, choose **Innioasis Y1** under **Player** in
the setup window.

Apple Lossless songs (not in Innioasis's list of formats) and WAV and
AIFF songs (the Y1 plays them but can't show their titles) aren't
copied; the Music tab lists them under **can't be synced**.
Turn on **Convert songs the Y1 can't play** (its **General** tab) to
send them as FLAC instead: lossless, with their tags and cover. FLAC is
chosen for you; AAC (smaller) is in the same menu.

The Y1 sorts an album's songs by file name or title, not by track number.
QueueSync starts each file name with its track number ("01 Title"), so
choose sorting by file name on the Y1 to hear albums in order.

The Y1 shows only the album art inside your song files. With **Add
covers** on (the Y1's **General** tab), QueueSync puts the album's cover
from Apple Music inside the copy of each song that has no art of its own.
Songs with their own art are copied as they are, and your Mac's files
never change. This works for AAC (`.m4a`) and MP3 songs.

---

## Connect your player

1. Turn on your Y1 and unlock its screen.
2. Connect the Y1 to your Mac with its USB-C cable.
3. On the Y1, press the center button to confirm **Turn on USB storage**.
   Your Mac shows it as a USB drive.
4. When you're done, eject the Y1, then press the center button again to
   turn USB storage off.

If your Mac doesn't show the Y1, check that its screen is unlocked and
USB storage is on, and try another cable: a charge-only cable won't work.

QueueSync puts music in **Music**, audiobooks and podcasts in
**Audiobooks**, and photos in **Photos**. It never changes the
Y1's own folders, such as **Android**, **Recording files**, or the files of
community software (`.rockbox`, `better-Y`, **Playlists**).

---

## Audiobooks, podcasts and photos

The Y1 remembers your place only in files in its **Audiobooks**
folder, and Innioasis's FAQ says that goes for podcasts too. So QueueSync
puts **podcasts in Audiobooks** as well, one folder per show, beside your
books. Episodes show in the Y1's Audiobooks app with your books, not in a
podcast section of their own. A book and a show never share a folder: if
they have the same name, the second one gets " (2)".

**Photos** go in **Photos**, one folder per album, each photo a JPEG
twice the size of the Y1's 480 × 360 screen. Open them in the Y1's
**Photo App**, which shows folders, then the photos in them.

---

## Update the library on your player

How the Y1 updates its library after a sync isn't documented. If new
music doesn't appear, restart the Y1.

Rockbox for the Y1 is a community app, not Rockbox itself, and QueueSync
doesn't support it yet.

---

## Card format

QueueSync never erases or formats a card. If it says the Y1's card is in a
format the Y1 can't read, isn't on the partition scheme the Y1
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** We haven't found a format option for the Y1 in Innioasis's own
documents. If the Y1's settings have one, use it: the player
makes the card the way it reads it best.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** (or **ExFAT**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
