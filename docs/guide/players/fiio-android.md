# FiiO Android player

QueueSync knows **FiiO's Android players**: the **JM21**, **M21**, **M23**,
**M25**, **M27**, **M33 R2R** and **DT11**, and older ones such as the M11
Plus, M11S, M15S and M17. It syncs **music**, **playlists** and **album
covers** to the **microSD card**, in a card reader. Audiobooks, podcasts and
photos aren't synced.

The **DT11** has no headphone output: it plays through a DAC connected to
its digital output. Syncing its card works the same as on the others.

This page is for the **FiiO Music** app the players come with. FiiO's
Snowsky players aren't Android and have their own pages.

What QueueSync knows comes from FiiO's manuals and support pages, not yet from a real
player. If something here is wrong on your player, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your FiiO and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **FiiO Android player** under **Player**.
4. When you're done, eject the card before you put it back in your FiiO.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

On some models, plugging the player in shows a **NO NAME** disk that only
holds an installer. It isn't the player's storage: don't set it up in
QueueSync.

QueueSync puts music in **Music**, one folder per artist and album, with a
`cover.jpg` in each album folder, and playlists at the top of the card. It
leaves Android's own folders alone.

FiiO's M27 page lists every format Apple's apps give. The M25, M33 R2R and
DT11 pages list them all but AAC (they say "MP3, OGG, WMA, etc."), and the
JM21, M21 and M23 pages don't list formats, so if a song won't play on yours,
please report it.

---

## Playlists

QueueSync writes playlists as `.m3u` files at the top of the card, the way
FiiO's guide for the JM21 and M21 says. FiiO Music shows them under
**Folder**, not under Playlists:

1. In FiiO Music, open **Folder**, then the card, and tap a playlist.
2. Tap the checkmark at the top right, select all, then tap the playlist icon.
3. Make a new playlist, or choose one to add the songs to.

A playlist's songs only play if FiiO Music finds the card at
`/storage/external_sd`, as FiiO's guide says. That isn't yet checked on
newer players, and on the two-card **M27** it may differ.

---

## Update the library on your player

After a sync, put the card back and turn the player on. In FiiO Music, open
**Settings** and tap **Scan for music**. Settings is the person at the bottom
right on the JM21, M21 and M27, and the gear at the top left on older players.

If short songs are missing, look at the scan settings (top right of that
screen): FiiO Music can skip songs under 60 seconds or below a certain size.

If covers are missing, turn on **Use cover image in the same folder** in FiiO
Music's Settings (version 3.3.0 or later).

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
