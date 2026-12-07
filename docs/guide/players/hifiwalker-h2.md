# HiFi Walker H2 / Surfans F20

QueueSync knows the **HiFi Walker H2** and the **Surfans F20** running
**Rockbox**, the open-source firmware. The two are the same player inside,
as are the **AIGO Eros Q**, **Eros K** and **AGPTek H3**: this page is for
all of them. It syncs music, playlists, album covers, audiobooks and
podcasts. QueueSync doesn't install or update Rockbox: install it with
Rockbox Utility first, choosing your player's brand and hardware version
(on the box or in the player's *About* screen). The player's own firmware
isn't supported yet.

What QueueSync knows about these players comes from Rockbox's
documentation and source, not yet from a real player on Rockbox.

---

## Before you start

The player keeps everything on its **microSD card**: there's no built-in
memory to sync. Rockbox reads only **FAT32** cards, and many cards come as
exFAT. To reformat one, use the player's own firmware (*System Settings ›
Reset › Format TF Card*) or Disk Utility (**MS-DOS (FAT)**, **Master Boot
Record**). Formatting erases the card. Rockbox itself lives in the player,
not on the card.

---

## Connect your player

1. Put a microSD card in your player and turn it on (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows the card as one disk.

You can also put the card in a card reader. Only take it out while the
player is turned off.

QueueSync puts music in **Music**, playlists in **Playlists**, audiobooks
in **Audiobooks** and podcasts in **Podcasts**. It never changes Rockbox's
own hidden `.rockbox` folder (themes, settings, the database) or
**Recordings**.

A player started into its own firmware isn't the Rockbox player: start it
into Rockbox to sync.

---

## Update the database on your player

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
