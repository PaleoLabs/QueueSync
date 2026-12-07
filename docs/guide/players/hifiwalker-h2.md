# HiFi Walker H2 / Surfans F20

QueueSync knows the **HiFi Walker H2** and the **Surfans F20**, on their
own firmware or on **Rockbox**, the open-source firmware. The two are the
same player inside, as are the **AIGO Eros Q**, **Eros K** and **AGPTek
H3**: this page is for all of them.

- **On Rockbox**, QueueSync syncs music, playlists, album covers,
  audiobooks and podcasts. QueueSync doesn't install or update Rockbox:
  install it first as Rockbox's manual for this player (the "Eros Q
  native" port) describes. You find your hardware version in HiFi
  Walker's firmware (*System Settings › About The Player › Version*), put
  the matching bootloader file on the card as `update.upt`, run *System
  Settings › Firmware Update*, then unzip Rockbox onto the card.
- **On HiFi Walker's own firmware**, QueueSync syncs music only. That
  firmware shows a cover only from a JPG named like each song, which
  QueueSync doesn't write, and reads playlists only from the card's root,
  so covers and playlists are off. It doesn't keep your place in each
  book or episode, so audiobooks and podcasts sync only to Rockbox. Apple
  Lossless songs aren't in HiFi Walker's list of formats, so they're
  converted or left out, as you choose.

What QueueSync knows about these players comes from Rockbox's
documentation and source and HiFi Walker's manual, not yet from a real
player.

---

## Before you start

The player keeps everything on its **microSD card**: there's no built-in
memory to sync. QueueSync uses **FAT32** cards: Rockbox reads only FAT32,
and HiFi Walker's firmware needs it for firmware updates. Many cards come
as exFAT. To reformat one, use the player's own firmware (*System Settings ›
Reset › Format TF Card*) or Disk Utility (**MS-DOS (FAT)**, **Master Boot
Record**). Formatting erases the card, **Rockbox included**: only
Rockbox's bootloader lives in the player, and Rockbox itself is on the
card (its hidden `.rockbox` folder). After formatting, or with a new card,
unzip Rockbox onto the card again. To start HiFi Walker's firmware once
Rockbox is installed, hold **Play** and **Power** while the player is off.

---

## Connect your player

1. Put a microSD card in your player and turn it on.
2. On HiFi Walker's firmware, choose **System Settings › USB Mode › USB**.
   Rockbox needs nothing.
3. Connect it to your Mac with its USB cable. Your Mac shows the card as
   one disk.

You can also put the card in a card reader. Only take it out while the
player is turned off.

QueueSync puts music in **Music**, playlists in **Playlists**, audiobooks
in **Audiobooks** and podcasts in **Podcasts**. It never changes Rockbox's
own hidden `.rockbox` folder (themes, settings, the database) or
**Recordings**.

QueueSync recognizes the player when it runs Rockbox. On HiFi Walker's
firmware it can't, so the first time, choose **HiFi Walker H2 / Surfans
F20** under **Player** in the setup window, and **HiFi Walker (stock)**
as its firmware. On that firmware, QueueSync puts music in **Music** and
never changes `update.upt`, the firmware update file.

---

## Update the library on HiFi Walker's firmware

With **Settings › Music Scan** on **Automatic**, the player updates its
library when the card goes in. On **Manual**, press the **Menu** button
to scan. Album, Artist and Genre need the songs' tags, which QueueSync
keeps.

---

## Update the database on Rockbox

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
the player's screen. They show in Now Playing when your Rockbox theme shows
album art (the standard theme does).

**Audiobooks and podcasts:** for the player to keep your place in each
file, turn on **Settings › General Settings › Automatic Resume**. To keep
your place when one file runs into the next, set **Resume on automatic
track change** to **In custom directories only** and enter
`/Audiobooks:/Podcasts`. Automatic Resume needs the database.
