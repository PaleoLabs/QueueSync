# Innioasis Y2

QueueSync knows the **Innioasis Y2** on its own firmware. It syncs
**music** (MP3, AAC and FLAC), **audiobooks**, **podcasts**, **photos** and
**album covers** inside your songs to the Y2's **built-in memory** and its
**microSD card**, each set up as its own drive. Playlists aren't synced
yet.

What QueueSync knows about the Y2 comes from Innioasis's documentation
and users' reports, not yet from a real Y2.

---

## Before you start

The Y2 has 8 GB of built-in memory and a microSD card slot (a 64 GB
card comes in the box). QueueSync can sync to both; the card has far more
room. QueueSync can't recognize the Y2 when you connect it, so the first
time, choose **Innioasis Y2** under **Player** in the setup window. The Y2
doesn't tell your Mac which drive is which, so the setup window asks
**Which drive is this?** for each one. The built-in memory is the
smaller one.

Apple Lossless songs (not in Innioasis's list of formats) and WAV and
AIFF songs (the Y2 plays them but can't show their titles) aren't
copied; the Music tab lists them under **can't be synced**.
Turn on **Convert songs the Y2 can't play** (its **General** tab) to
send them as FLAC instead: lossless, with their tags and cover. FLAC is
chosen for you; AAC (smaller) is in the same menu.

The Y2 shows only the album art inside your song files. With **Add
covers** on (the Y2's **General** tab), QueueSync puts the album's cover
from Apple Music inside the copy of each song that has no art of its own.
Songs with their own art are copied as they are, and your Mac's files
never change. This works for AAC (`.m4a`) and MP3 songs.

---

## Connect your player

1. Turn on your Y2 and unlock its screen.
2. Connect the Y2 to your Mac with its USB-C cable. On the Y2, press the
   center button to confirm **Turn on USB storage**.
3. Your Mac may show two drives: the Y2's built-in memory and its card.
   QueueSync can sync to both.
4. When you're done, eject both drives before you unplug the Y2.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Y2, check that its screen is unlocked and
USB storage is on, and try another cable: a charge-only cable won't work.

QueueSync puts music in **Music**, audiobooks and podcasts in
**Audiobooks**, and photos in **Photos**, on each drive. It never changes the Y2's own folders, such as **Android**, **Themes**,
**Playlists** or **Recording**, or the community **Y2Player** app's
folder.

---

## Audiobooks, podcasts and photos

The Y2 remembers your place (and speed) only in files in its **Audiobooks**
folder, and Innioasis's FAQ says that goes for podcasts too. So QueueSync
puts **podcasts in Audiobooks** as well, one folder per show, beside your
books. Episodes show in the Y2's Audiobooks app with your books, not in a
podcast section of their own. A book and a show never share a folder: if
they have the same name, the second one gets " (2)".

**Photos** go in **Photos**, one folder per album, each photo a JPEG
twice the size of the Y2's 480 × 360 screen. Open them in the Y2's
**Photo App**, which shows folders, then the photos in them.

---

## Update the library on your player

How the Y2 updates its library after a sync isn't documented. If new
music doesn't appear, restart the Y2.

---

## Card format

QueueSync never erases or formats a card. If it says the Y2's card is in a
format the Y2 can't read, isn't on the partition scheme the Y2
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** We haven't found a format option for the Y2 in Innioasis's own
documents. If the Y2's settings have one, use it: the player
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
