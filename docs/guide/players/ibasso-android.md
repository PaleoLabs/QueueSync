# iBasso Android player

QueueSync knows **iBasso's Android players**: the **DX160**, **DX170**,
**DX180**, **DX220**, **DX240**, **DX260**, **DX260 MK2**, **DX270**,
**DX300**, **DX300 MAX**, **DX320**, **DX320 MAX** and **DX340**.
It syncs **music**, **playlists** and **album covers** to the **microSD
card**, in a card reader. Audiobooks, podcasts and photos aren't synced.

This page is for **Mango Player**, the music app they come with. Some models
can also start in **Mango OS**, a music-only mode that iBasso says works much
the same way. The
DX120 and older players aren't Android, so this page isn't for them.

This comes from iBasso's manuals and from reviews, and none of it from a real
player yet. If something here is wrong on your player, please say so on the
player list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your iBasso and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **iBasso Android player** under **Player**.
4. When you're done, eject the card before you put it back in your iBasso.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with the
covers inside the songs, and playlists at the top of the card. It leaves
Android's own folders alone.

---

## Playlists

QueueSync writes playlists as `.m3u` files at the top of the card, beside the
**Music** folder. Mango Player adds them when it scans:

1. In Mango Player, open **Settings** (the gear at the top right of the
   playing screen), then **Media Scan**.
2. Choose the SD card and turn on **Scan M3U Playlist**.
3. Tap **Start**.

The manuals for the DX180, DX260, DX260 MK2, DX270 and DX340 show **Scan M3U
Playlist**. The other manuals say the player supports `.m3u` playlists but
don't show how to add them.

iBasso doesn't say how the songs should be listed in the file. A review of
the DX180 found that some playlists made on a computer showed each song
**twice**. QueueSync lists songs the way the review says Mango Player does
(`Music/Artist/Album/Song`), but nobody has tried it yet. If your songs show
up twice, scan with **Scan M3U Playlist** off and browse your music without
the playlists.

---

## Update the library on your player

After a sync, put the card back and turn the player on. In Mango Player, open
**Settings** (the gear at the top right of the playing screen), choose **Media
Scan**, then the SD card, then **Start**. A review of the DX180 says it
doesn't scan by itself.

On a **DX160** or **DX220**, open **Settings**, then **Advanced**, then
**Scanning**. Choose the SD card and tap **Start**.

A **DX270** remembers a card it has scanned and shows the same songs when you
put the card back, so scan again after each sync.

If a short song is missing on a model with those switches, check that **Skip Short Duration** (songs under 30
seconds) and the skip for files under 500 KB are off on that screen.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format your player can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The player's way.** Android can format a card in its Settings, usually
under **Storage**. If it offers a choice, choose **portable storage**. A
card set up as the player's own (internal) storage is encrypted, so your
Mac can't read it, and changing it back erases it.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and
   Scheme **Master Boot Record**, then click **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
