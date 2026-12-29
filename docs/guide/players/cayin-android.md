# Cayin Android player

QueueSync knows **Cayin's Android players**: the **N6iii**, **N3Ultra**,
**N30LE** and **N8ii**. It syncs **music** and **album covers** to the
**microSD card**, in a card reader. Playlists, audiobooks, podcasts and
photos aren't synced.

This comes from Cayin's quick user guides and from owners, and none of it
from a real player yet. Cayin doesn't publish a guide for the N7, N8iii or
N6ii, so they aren't on this list; **Other Android player** works for them.
If something here is wrong on your player, please say so on the player list's
page on GitHub, with what you saw: a real player's report counts for more
than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your Cayin and take out its microSD card. Cayin says to turn the
   player off before you take the card out or put it in.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Cayin Android player** under **Player**.
4. When you're done, eject the card before you put it back in your Cayin.

If macOS says it can't read the card, **don't initialize it**: that erases
it ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with the
covers inside the songs. It leaves Android's own folders alone.

Cayin's guides for these models say only that Cayin Music plays "all
popular" formats. Cayin's format table for the N7, which runs the same app,
lists MP3, AAC, Apple Lossless, FLAC, WAV and AIFF, so QueueSync copies all
of them as they are. If Apple Lossless or AIFF songs don't play on your
Cayin, please say so, and turn on **Convert songs the Cayin can't play** on
the player's **General** tab.

---

## What isn't synced

- **Playlists.** Cayin's guides don't mention playlist files. One owner of
  an older Cayin put `.m3u` files at the top of the card, but nothing says
  how Cayin Music reads them, so QueueSync doesn't make them yet.
- **Audiobooks and podcasts.** QueueSync found no mention of them from
  Cayin.

---

## Update the library on your player

Cayin Music doesn't find new songs by itself. After a sync, put the card back,
turn the player on and open **Cayin Music**. Tap the rudder icon, or swipe in
from the left, to open its menu, and choose **Music scanning** (on some
models it's **Scan Music**). On an **N3Ultra**, it's in **Music Settings**.

Until the scan is done, new songs show only under **Folder**. Owners say the
scan skips songs **under 60 seconds** or **below 500 KB** at first; turn
those settings off if short songs don't show.

The **N8ii** also comes with **HiBy Music**, which has its own scan: see the
[HiBy Android player](hiby-android.md#update-the-library-on-your-player)
page.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format your player can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

Cayin's guides don't say which format to use. They say the players were
tested with cards of 1 TB (N30LE) and 2 TB (N6iii), and cards that large come
as **ExFAT**.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** and Scheme **Master Boot
   Record**, then click **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
