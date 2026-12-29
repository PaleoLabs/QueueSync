# Shanling M0 Pro

QueueSync knows the **Shanling M0 Pro** on Shanling's own firmware (MTouch,
the same family as the Shanling Q2's). It syncs **music** (MP3, AAC, Apple Lossless, FLAC, WAV and AIFF),
**playlists**, **album covers** inside your songs and **audiobooks** to
the M0 Pro's **microSD card**. Podcasts and photos aren't synced.

What QueueSync knows about the M0 Pro comes from Shanling's spec page,
firmware notes and reviews, not yet from a real M0 Pro.

---

## Before you start

The M0 Pro has no built-in memory: put a microSD card in before you start
(Shanling formats its cards exFAT). QueueSync can't recognize the M0 Pro when
you connect it, so the first time, choose **Shanling M0 Pro** under
**Player** in the setup window.

Shanling doesn't mention podcasts for the M0 Pro, so they aren't synced,
and it has no photo viewer.

---

## Connect your player

1. Put a microSD card in your M0 Pro, then turn it on.
2. On the M0 Pro, open **System settings › USB Mode** and choose **USB
   Storage** (not USB DAC or USB Audio).
3. Connect the M0 Pro to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the M0 Pro.

You can also put the card in a card reader. Only take the card out while
the M0 Pro is turned off. Owners report that the card sometimes doesn't show
in USB Storage mode; a card reader always works.

QueueSync puts music in **Music**, one folder per artist and album, and
never changes anything outside **Music**, **Audiobooks**,
**_explaylist_data** and its own hidden **.queuesync** folder.

---

## Audiobooks

QueueSync puts audiobooks in **Audiobooks**, one folder per book.
Shanling added `.m4b` audiobook files in firmware 1.7, but the M0 Pro has
no audiobook section: books show up with your music, in the library and in
shuffle. To pick up
where you stopped, set **Resume Mode** to **Location**; it keeps one place
for the whole player, not one for each book.

---

## Album art

With **Add covers** on (the M0 Pro's **General** tab), QueueSync puts the
album's cover from Apple Music, as a JPEG up to 1000 pixels, inside the
copy of each song that has no art of its own. Reviewers say the M0 Pro shows
art inside the songs; whether it also reads a `cover.jpg` beside them
isn't known yet.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in the
**_explaylist_data** folder, the folder Shanling's players import from.
Song paths start with `A:\`, as reviewers write them for the M0 Pro; this
isn't yet checked on a player. After a sync, import them on the M0 Pro: open
**Playlist**, tap the **…** button and choose **Import playlists**.
Imported playlists are listed alphabetically.

---

## Update the library on your player

After a sync, open **Settings › Update Music** on the M0 Pro so new songs
show up.

---

## Card format

QueueSync never erases or formats a card. If it says the M0 Pro's card is in a
format the M0 Pro can't read, isn't on the partition scheme the M0 Pro
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** We haven't found a format option for the M0 Pro in Shanling's own
documents (we couldn't read its quick start guide). If the M0 Pro's settings have one, use it: the player
makes the card the way it reads it best.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
