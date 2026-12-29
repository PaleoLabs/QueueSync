# Innioasis G3

QueueSync knows the **Innioasis G3**, Innioasis's Android player with a
touch screen. It syncs **music**, **playlists**, **album covers** and
**photos** to the **microSD card**, in a card reader. Audiobooks and
podcasts aren't synced.

The Y1 and Y2 aren't Android and have their own pages: [Y1](innioasis-y1.md)
and [Y2](innioasis-y2.md). The **G1**, **G5** and **Q8** (also sold as the
Timmkoo Q8) look similar, but no guide for them could be read, so use
[Other Android player](android-other.md) for them.

This comes from Innioasis's G3 manual, and none of it from a real player yet.
Innioasis's help pages on its website for the G3 describe other models, so
go by this page and the manual. If something here is wrong on your player,
please say so on the player list's page on GitHub, with what you saw: a real
player's report counts for more than a manual.

---

## Connect your player

Over USB, the G3 doesn't show up on a Mac as a drive (Innioasis's manual
suggests an app called OpenMTP for that), so QueueSync syncs its **microSD
card in a card reader**. It can't reach the G3's built-in storage: your music
goes on the card.

1. Turn off your G3 and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Innioasis G3** under **Player**.
4. When you're done, eject the card before you put it back in your G3.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with the
covers inside the songs, and playlists in **Playlists**. Apart from adding
your photos to **Pictures** ([Photos](#photos)), it leaves Android's own
folders alone.

Innioasis lists MP3, M4A, AAC, FLAC and WAV, but not Apple Lossless or AIFF,
so those songs are listed under **can't be synced**. Turn on **Convert songs
the G3 can't play** on the **General** tab to send copies it can play.

QueueSync found no mention of audiobooks or podcasts from Innioasis for
the G3, so it doesn't sync them.

---

## Playlists

QueueSync writes `.m3u` files in **Playlists**, with paths relative to that
folder. In the **Music** app, open the **Playlist** list, choose **Import
playlist** and pick them there.

Innioasis's manual says a playlist's song paths must match where the songs
are on the player, without saying how they're written. Whether relative
paths work isn't yet checked on a player.

---

## Photos

QueueSync puts photos in **Pictures**, Android's own folder for pictures,
one folder per album, beside any pictures already there. Open them in the
G3's **Gallery** app, which should list each folder as an album, as Android
galleries usually do (Innioasis's manual doesn't say). Photos you put in
**Pictures** or **DCIM** yourself are never changed.

Innioasis's manual describes the Gallery but doesn't give the screen's size
in pixels. A retailer gives 480 × 800 for the G1, which shares the G3's
manual, so QueueSync copies each photo as a JPEG of 960 × 1600 at most
(twice that). Photos aren't yet checked on a player.

---

## Update the library on your player

After a sync, put the card back and turn the G3 on. In the **Music** app, tap
the menu icon in the main window and choose **Music scan**, then **Scan
all**. Innioasis recommends a scan after each transfer.

To see covers, turn on **Album cover display** in the Music app's
**Settings**.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format your player can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

Innioasis's manual doesn't say which format to use. It says the G3 takes
cards up to 1 TB (in one place, 2 TB).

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
