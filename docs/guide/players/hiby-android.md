# HiBy Android player

QueueSync knows **HiBy's Android players**: the **R4**, **R6 III**,
**R6 Pro II**, **R6 Pro MAX**, **R8 II**, **M300**, **M500 MIKU**, **RS6**,
**RS8** and **RS8 II**. It syncs **music**, **playlists** and **album covers** to the
**microSD card**, in a card reader. Audiobooks, podcasts and photos aren't
synced.

The R1, R3 II and R3 Pro II run HiBy's own system instead of Android and have
their own pages: [R1](hiby-r1.md), [R3 II (2025)](hiby-r3ii-2025.md) and
[R3 Pro II](hiby-r3proii.md). This page is for the **HiBy Music** app the
Android players come with.

What QueueSync knows comes from HiBy's guides and owners' reports, not yet
from a real player. If something here is wrong on your player, please say so
on the player list's page on GitHub, with what you saw: a real player's
report counts for more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your HiBy and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **HiBy Android player** under **Player**.
4. When you're done, eject the card before you put it back in your HiBy.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with a
`cover.jpg` in each album folder, and playlists at the top of the card. It
leaves Android's own folders alone.

HiBy's guide to HiBy Music doesn't mention audiobooks or podcasts, so
QueueSync doesn't sync them.

---

## Playlists

QueueSync writes playlists as `.m3u` files at the top of the card, beside the
**Music** folder. In HiBy Music, open **Playlist**, choose **Import
playlist** and pick them there.

Or let HiBy Music make them when it scans: in **File scanning**, turn on
**Create playlists based on m3u files while scanning** (it's off at first).

HiBy's guide says a playlist with relative paths must be in the same folder
as its songs. Owners report that relative paths work, so QueueSync puts the
playlists above the songs. This isn't yet checked on a player.

---

## Update the library on your player

After a sync, put the card back and turn the player on. In HiBy Music, open
**File scanning** from the side menu and tap **Scan all**.

HiBy Music skips songs **under 60 seconds** or **below 500 KB** unless you
turn those two settings off in **File scanning**. Do that once, or short
songs won't show.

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
