# Other Android player

Use **Other Android player** for a music player that runs Android and has no
page of its own. ([FiiO](fiio-android.md), [HiBy](hiby-android.md),
[Sony](sony-android.md), [Shanling](shanling-android.md),
[iBasso](ibasso-android.md), [Astell & Kern](astell-kern-android.md),
[Cayin](cayin-android.md) and the [Innioasis G3](innioasis-g3.md) have one.)
It's also the page for budget Android players such as the **Surfans F20 Pro**
and **F20 Pro+**, **HiFi Walker G7** and **G7 Pro** and **AGPTEK T08X**,
whose makers' guides were read but say too little for a page of their own.
QueueSync syncs **music**, **playlists** and **album covers** to its
**microSD card**, in a card reader. Audiobooks, podcasts and photos aren't
synced.

What QueueSync knows here is what Android players share, from Android's
documentation, not from a device. The rest depends on your player's music app.
If something here is wrong on your player, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a manual.

---

## Connect your player

Over USB, an Android player doesn't show up on a Mac as a drive, so QueueSync
syncs its **microSD card in a card reader**. It can't reach the player's
built-in storage: your music goes on the card.

1. Turn off your player and take out its microSD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, click **Set Up…** next to the card in the sidebar and
   choose **Other Android player** under **Player**.
4. When you're done, eject the card before you put it back in your player.

If macOS says it can't read the card, **don't initialize it**: that erases
it. The card may be set up as the player's own storage, which a Mac can't
read ([Card format](#card-format)).

QueueSync puts music in **Music**, one folder per artist and album, with a
`cover.jpg` in each album folder, and playlists in **Playlists**. It leaves
Android's own folders alone.

Every Android player plays MP3, AAC, FLAC and WAV. Apple Lossless and AIFF
depend on the music app, so those songs are listed under **can't be synced**.
Turn on **Convert songs the Android player can't play** on the **General** tab
to send copies it can play.

---

## Playlists

QueueSync writes `.m3u` files in **Playlists**, with paths relative to that
folder. If your music app can import playlists, import them from there. Some
apps can't.

---

## Update the library on your player

After a sync, put the card back and turn the player on. If new music doesn't
appear, scan for music in your music app.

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

Some players read only one format. AGPTEK's T08X guide says it reads only
**FAT32**, which is **MS-DOS (FAT)** in Disk Utility; a FAT32 card can't hold
a file of 4 GB or more. HiFi Walker's G7 guide says it takes cards up to
128 GB.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
