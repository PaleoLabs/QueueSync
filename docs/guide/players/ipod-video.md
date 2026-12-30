# iPod (5th generation)

QueueSync knows the **iPod (5th generation)** (the iPod Video: 5G and 5.5G,
30, 60 or 80 GB) running **Rockbox**, the open-source firmware. It syncs
music, playlists, album covers, audiobooks, podcasts and photos. QueueSync
doesn't
install or update Rockbox: install it with Rockbox Utility first. Apple's
own firmware isn't supported: it needs Finder or iTunes.

What QueueSync knows about the iPod comes from Rockbox's documentation and
source, and was checked on a 5.5G iPod on Rockbox: music, Database,
playlists, covers, audiobooks and podcasts. Photos aren't checked on an
iPod yet.

**RockWheel.** [RockWheel](https://github.com/ssarkisy/RockWheel), a
firmware built on Rockbox, works too: set the iPod up as Rockbox. It was
checked on a 5.5G iPod: songs, artists, albums, Cover Flow, playlists,
audiobooks (with covers) and podcasts. A few things differ from Rockbox:

- QueueSync can't recognize the iPod when you plug it in, so the first
  time, click **Set Up…** next to it in the sidebar and choose **iPod (5th
  generation)** under **Player**.
- Skip Rockbox's **Database** steps after a sync. RockWheel updates its
  own library when you unplug the iPod, and shows covers once it has.
- Playlists from QueueSync are in **Playlists › Unsynced**.
- Podcast episodes are listed under **Unknown Album**, without the show's
  cover.
- Photos from QueueSync don't show in RockWheel's **Photos**, which only
  shows photos synced with Finder or iTunes. Leave **Sync photos** off.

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
in **Audiobooks**, podcasts in **Podcasts** and photos in **Photos**. It
never changes Rockbox's
own hidden `.rockbox` folder (themes, settings, the database) or
**Recordings**, nor iTunes' hidden `iPod_Control` folder.

Set your iPod up while it runs Rockbox: QueueSync recognises it from
Rockbox's USB name. Once it's set up, QueueSync still knows it in Apple's
disk mode, by its disk, and syncs it the same way.

---

## Update the database on your iPod

New music shows in Rockbox's **Files** straight away. To see it in
**Database** (by artist, album and so on), choose **Settings › General
Settings › Database › Update Now** after a sync, or turn on **Auto Update**
there once to update it each time the player starts. The first time, choose **Initialize Now** instead: Update Now
does nothing until the database exists. The Sync Complete window shows this step too.

Playlists are `.m3u8` files in **Playlists**: open one from **Files**.
There's nothing to import. Rockbox's playlist viewer lists songs by file
name ("02 Sledgehammer"). To see titles instead, try **Settings › General
Settings › Playlists › Playlist Viewer Settings › Track Display** (its
choices differ between Rockbox versions).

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
partition with Apple's firmware and Rockbox's bootloader; erasing it leaves
the iPod unable to start until you restore it. QueueSync never warns about
the iPod's partitions.

If QueueSync says the iPod's disk is in a format it can't use (an iPod set
up on a Mac is **Mac OS Extended**), restore it as a **Windows** iPod, as
Rockbox Utility explains, then install Rockbox again. Restoring erases
everything on the iPod.
