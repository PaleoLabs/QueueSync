# Shanling M1 Plus

QueueSync knows the **Shanling M1 Plus** on Shanling's own firmware (MTouch,
the same family as the Shanling Q2's). It syncs **music** (MP3, AAC, Apple Lossless, FLAC, WAV and AIFF),
**playlists** and **album covers** inside your songs to the M1 Plus's
**microSD card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the M1 Plus comes from Shanling's quick start
guide, spec page and firmware notes, and from reviews, not yet from a real
M1 Plus.

---

## Before you start

The M1 Plus has no built-in memory: put a microSD card in before you start
(Shanling formats its cards exFAT). QueueSync can't recognize the M1 Plus when
you connect it, so the first time, choose **Shanling M1 Plus** under
**Player** in the setup window.

Shanling doesn't mention audiobooks or podcasts for the M1 Plus, so they
aren't synced, and it has no photo viewer.

---

## Connect your player

1. Put a microSD card in your M1 Plus, then turn it on.
2. On the M1 Plus, swipe down from the top of the screen and set the USB
   switch to **USB Storage** (not USB Audio or USB DAC).
3. Connect the M1 Plus to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the M1 Plus.

You can also put the card in a card reader. Only take the card out while
the M1 Plus is turned off. Owners report that the card sometimes doesn't show
in USB Storage mode; a card reader always works.

QueueSync puts music in **Music**, one folder per artist and album, and
never changes anything outside **Music**, **_explaylist_data** and its own
hidden **.queuesync** folder.

---

## Album art

With **Add covers** on (the M1 Plus's **General** tab), QueueSync puts the
album's cover from Apple Music, as a JPEG up to 1000 pixels, inside the
copy of each song that has no art of its own. Reviewers say the M1 Plus shows
art inside the songs; whether it also reads a `cover.jpg` beside them
isn't known yet. One owner reports that the M1 Plus often doesn't show the
art inside Apple Lossless files.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in the
**_explaylist_data** folder, the folder Shanling's players import from.
Song paths start with `A:\`, as reviewers write them for the M1 Plus; this
isn't yet checked on a player. After a sync, import them on the M1 Plus: open
**Playlist**, tap the **…** button and choose **Import playlists**.
Imported playlists are listed alphabetically.

---

## Update the library on your player

After a sync, open **Update Library** on the M1 Plus and choose **Scan
music now**. It takes about five minutes for 10,000 songs.

---

## Card format

QueueSync never erases or formats a card. If it says the M1 Plus's card is in a
format the M1 Plus can't read, isn't on the partition scheme the M1 Plus
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** Shanling's firmware 2.1 notes add card formatting on
the M1 Plus, but its quick start guide doesn't name the menu item. If the
M1 Plus's settings have it, use it.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
