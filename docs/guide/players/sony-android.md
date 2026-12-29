# Sony Android Walkman

QueueSync knows **Sony's Android Walkmans**: the **NW-A100** and **NW-A300**
series (A105, A106, A306, A307), **NW-ZX500** and **NW-ZX700** series (ZX505,
ZX507, ZX706, ZX707), and the **NW-WM1AM2**, **WM1ZM2**, **WM1AM3** and
**WM1ZM3**. It syncs **music**, **playlists** and **album covers** to the
**microSD card**, in a card reader. Audiobooks, podcasts and photos aren't
synced.

Older Walkmans that aren't Android, such as the A45, A55 and ZX300, have
their own page: [Sony Walkman](sony-walkman.md). This page is for Sony's own
**Music player** app.

What QueueSync knows comes from Sony's Help Guides, not yet from a real
Walkman. If something here is wrong on yours, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. On your Walkman, open **Settings › Storage** and eject the card: tap the
   eject icon beside its name, or the options button and **Eject**. Then take
   it out.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Sony Android Walkman** under **Player**.
4. When you're done, eject the card before you put it back in your Walkman.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, the only
folder on the card Music player reads unless you add others. Covers go inside
the songs. QueueSync leaves Android's own folders alone.

Sony says taking the card out, which every sync needs, makes the Walkman
forget your place, its play queue and the favorites stored for that card. On
the NW-A300, NW-ZX700, NW-WM1AM2 and newer models, the card's songs also leave
the playlists you made on the Walkman.

Sony's guides list every format Apple's apps give. A file of 4 GB or more
won't play.

---

## Playlists (untested)

QueueSync puts your playlists **inside the Music folder**, as `.m3u8` files
whose song paths start from there (`Artist/Album/01 Song.m4a`). Music player
lists them under **Playlists** after it reads the card.

**Not yet confirmed on a Walkman.** Sony's guide says Music player reads
`.m3u` playlists and shows them inside the Music folder, but doesn't say
how their song paths are written. This layout is the one the maker of a Mac
playlist app says works on an NW-A300's card, and the one owners use on the
Walkman's built-in memory. The Walkman page's Music tab says so too. If your
playlists don't show, open Music player's **Settings** and tap **Update
database**; if they still don't, please say what you saw on GitHub.

A playlist you put in the Music folder yourself is left alone.

---

## What isn't synced

- **Audiobooks and podcasts.** Sony's guides don't mention them for these
  Walkmans.

---

## Update the library on your player

After a sync, put the card back and turn the Walkman on. Music player adds
the songs by itself; on a full card that can take 10 minutes or longer.

If new music doesn't appear, open Music player's options menu, choose
**Settings** and tap **Update database**.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format your player can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way: on the Walkman.** Sony says to format a card on the
Walkman before you use it: swipe up on the Home screen, choose **Settings ›
Storage**, tap the card's name, then the options button, and choose
**Format** (**Storage settings › Format**, or **Format SD card for portable
storage**, on some models). A card set up as
the player's own (internal) storage is encrypted, so your Mac can't read it.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and
   Scheme **Master Boot Record**, then click **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
