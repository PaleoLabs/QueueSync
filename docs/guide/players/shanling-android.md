# Shanling Android player

QueueSync knows **Shanling's Android players**: the **M3X**, **M3 Ultra**,
**M3 Plus**, **M6**, **M6 Pro**, **M6 Ultra**, **M7**, **M8**, **M8T**,
**M9** and **M9 Plus**. It syncs **music**, **playlists** and **album
covers** to the **microSD card**, in a card reader. Audiobooks, podcasts and
photos aren't synced.

Shanling's other players aren't Android. The [Q2](shanling-q2.md),
[M0 Pro](shanling-m0-pro.md) and [M1 Plus](shanling-m1-plus.md) have their
own pages, and the M5 Ultra isn't in QueueSync yet. This page is for the
**Shanling Music** app the Android players come with.

Shanling says little about that app, so much of this comes from a review and
owners' reports, and none of it from a real player yet. If something here is
wrong on your player, please say so on the player list's page on GitHub, with
what you saw: a real player's report counts for more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your Shanling and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Shanling Android player** under **Player**.
4. When you're done, eject the card before you put it back in your Shanling.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with the
covers inside the songs, and playlists at the top of the card. It leaves
Android's own folders alone.

Shanling doesn't list the formats the app plays, so QueueSync doesn't count
on Apple Lossless: it leaves those songs out, unless you turn on **Convert
songs the Shanling can't play** on the player's **General** tab, which makes
FLAC copies.

---

## Playlists

QueueSync writes playlists as `.m3u` files at the top of the card, beside the
**Music** folder. Shanling doesn't say how to import them, and the steps
differ by model. Owners report two ways in the Shanling Music app:

- Make a new playlist, then open the `.m3u` file from **Folders** (M6).
- In **Playlists**, tap the import icon. On the M3X, the file first had to
  be copied to the player's built-in storage, in `shanlingApp/Playlist`.
  That may break these playlists, because their songs are on the card.

If neither works on yours, your songs still play without them.

---

## Update the library on your player

After a sync, put the card back and turn the player on. In the Shanling Music
app, open the menu and choose **Library Update**, its first item.

You can also browse **Folders** without updating. Shanling's guide says this
for the M6 and M6 Pro; other models may differ.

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
