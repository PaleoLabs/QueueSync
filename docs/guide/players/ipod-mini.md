# iPod mini

QueueSync knows the **iPod mini** (1st and 2nd generation, and ones with a
CompactFlash or SD card in place of the Microdrive) running **Rockbox**,
the open-source firmware. It syncs music, playlists, album covers,
audiobooks and podcasts. QueueSync doesn't install or update Rockbox:
install it with Rockbox Utility first. Apple's own firmware isn't
supported: it needs Finder or iTunes.

What QueueSync knows about the iPod mini comes from Rockbox's
documentation and source, and was checked on a flash-modded iPod mini
running Rockbox: syncing music, playlists, covers and audiobooks, the
database, resuming an audiobook, and ejecting. It works like the
[iPod (5th generation)](ipod-video.md).

---

## Before you start

Rockbox needs an iPod **formatted for Windows** (FAT32). If yours was set
up on a Mac, restore it as a Windows iPod first (Rockbox Utility explains
how): restoring erases it. Rockbox installs beside Apple's firmware, so you
can still start the iPod into either.

**Don't erase the iPod in Disk Utility.** Its disk holds a hidden partition
with Apple's firmware and Rockbox's bootloader; erasing it leaves the iPod
unable to start until you restore it. QueueSync never suggests erasing an
iPod.

---

## Connect your iPod

1. Turn on your iPod (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows the iPod as one disk.

QueueSync puts music in **Music**, playlists in **Playlists**, audiobooks
in **Audiobooks** and podcasts in **Podcasts**. It never changes Rockbox's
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
the iPod mini's small screen (110 pixels). They show in grey in Now
Playing when your Rockbox theme shows album art (the standard theme does).

**Audiobooks and podcasts:** for the iPod to keep your place in each file,
turn on **Settings › General Settings › Automatic Resume**. To keep your
place when one file runs into the next, set **Resume on automatic track
change** to **In custom directories only** and enter
`/Audiobooks:/Podcasts`. Automatic Resume needs the database.

---

## Card format

**Don't erase or format the iPod in Disk Utility.** Its disk holds a hidden
partition with Apple's firmware and Rockbox's bootloader; erasing it leaves
the iPod unable to start until you restore it. QueueSync never warns about
the iPod's partitions.

If QueueSync says the iPod's disk is in a format it can't use (an iPod set
up on a Mac is **Mac OS Extended**), restore it as a **Windows** iPod, as
Rockbox Utility explains, then install Rockbox again. Restoring erases
everything on the iPod.
