# iPod classic

QueueSync knows the **iPod classic** (6th and 7th generation: 80, 120 and
160 GB, and flash-modded ones) running **Rockbox**, the open-source
firmware. It syncs music, playlists, album covers, audiobooks, podcasts
and photos.
QueueSync doesn't install or update Rockbox: install it first, as
Rockbox's manual for the iPod classic explains. Apple's own firmware isn't
supported: it needs Finder or iTunes.

What QueueSync knows about the iPod classic comes from Rockbox's
documentation and source, not from a device. It works like the
[iPod (5th generation)](ipod-video.md), which was checked on a device.

---

## Before you start

Rockbox needs an iPod **formatted for Windows** (FAT32). If yours was set
up on a Mac, restore it as a Windows iPod first: restoring erases it.

On the iPod classic, Rockbox's bootloader is installed with a tool called
**mks5lboot**, with the iPod in DFU mode; Rockbox's manual has the steps.
It keeps Apple's firmware: hold **Menu** while the iPod starts to use it.

**Flash-modded iPods:** on the earliest iPod classics (models MB029,
MB145, MB147 and MB150), Apple's own firmware can't use a drive over
128 GB, and Rockbox's manual warns that starting it with a bigger one
corrupts the data. Rockbox itself works with any size.

**Don't erase the iPod in Disk Utility.** Its disk holds a hidden partition
with Apple's firmware; erasing it removes Apple's firmware and Rockbox
until you restore the iPod. QueueSync never suggests erasing an iPod.

---

## Connect your iPod

1. Turn on your iPod (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows the iPod as one disk.

QueueSync puts music in **Music**, playlists in **Playlists**, audiobooks
in **Audiobooks**, podcasts in **Podcasts** and photos in **Photos**. It
never changes Rockbox's
own hidden `.rockbox` folder (themes, settings, the database) or
**Recordings**, nor iTunes' hidden `iPod_Control` folder.

Set your iPod up while it runs Rockbox: QueueSync recognises it from
Rockbox's USB name. Once it's set up, QueueSync still knows it by its disk
in Apple's disk mode or on Apple's firmware, but doesn't sync it then:
Apple's firmware can't show music synced for Rockbox. Its page says it
**isn't running Rockbox right now**; restart it into Rockbox and connect it
again to sync.

---

## Update the database on your iPod

New music shows in Rockbox's **Files** straight away. To see it in
**Database** (by artist, album and so on), choose **Settings › General
Settings › Database › Update Now** after a sync, or turn on **Auto Update**
there once to update it each time the player starts. The first time, choose **Initialize Now** instead: Update Now
does nothing until the database exists. The Sync Complete window shows this step too.

Playlists are `.m3u8` files in **Playlists**: open one from **Files**.
There's nothing to import.

**Album covers** are saved as `cover.jpg` in each album's folder, sized for
the iPod's screen. They show in Now Playing when your Rockbox theme shows
album art (the standard theme does).

**Audiobooks and podcasts:** for the iPod to keep your place in each file,
turn on **Settings › General Settings › Automatic Resume**. To keep your
place when one file runs into the next, set **Resume on automatic track
change** to **In custom directories only** and enter
`/Audiobooks:/Podcasts`. Automatic Resume needs the database.

**Photos** go in **Photos**, one folder per album, each photo a JPEG
twice the size of the iPod's 320 × 240 screen. Rockbox has no photo
library: open **Files › Photos**, choose an album, then a photo, and
Rockbox's image viewer shows it. In the viewer, the buttons go to the next
or previous photo in the album, and its menu starts a slideshow.

---

## Card format

**Don't erase or format the iPod in Disk Utility.** Its disk holds a hidden
partition with Apple's firmware; erasing it removes Apple's firmware and
Rockbox until you restore the iPod. QueueSync never warns about the iPod's
partitions.

If QueueSync says the iPod's disk is in a format it can't use (an iPod set
up on a Mac is **Mac OS Extended**), restore it as a **Windows** iPod, then
install Rockbox again. Restoring erases everything on the iPod.
