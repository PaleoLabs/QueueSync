# Mechen M30

QueueSync knows the **Mechen M30** on Mechen's own firmware. It syncs
**music** (MP3, FLAC, WAV and AIFF) and **album covers** inside your songs
to the M30's **microSD card**. Playlists, audiobooks, podcasts and photos
aren't synced.

What QueueSync knows about the M30 comes from Mechen's manual and its
FAQ, not yet from a real M30. If something here is wrong on yours, please
say so on the player list's page on GitHub, with what you saw: a real
player's report counts for more than a manual.

---

## Before you start

The M30 has no built-in memory: your music goes on its **microSD card**.
QueueSync can't recognize the M30 when you connect it, so the first time,
choose **Mechen M30** under **Player** in the setup window.

Mechen's manual lists **MP3**, **FLAC**, **WAV** and **AIFF**, among
others. It says AAC plays **in mono only**, so QueueSync doesn't send AAC
to the M30, and Apple Lossless isn't in the list. Songs it can't play
aren't copied; the Music tab lists them under **can't be synced**. Turn on
**Convert songs the M30 can't play** (its **General** tab) to send them as
FLAC instead: lossless, in stereo, with their tags and cover.

The M30 reads **no playlist files**: it has three lists of its own, which
you fill one song at a time on the player, so QueueSync doesn't sync
playlists. Mechen suggests using folders as playlists. The M30 has no
podcast section and doesn't show pictures, so podcasts and photos aren't
synced either.

The M30's **Music** view shows at most **4,000 songs**. With more on the
card, play them from **Folder view**.

---

## Album art

The M30 shows a small cover from inside each song: a **JPEG** of at most
**640 × 640** pixels (PNG covers don't show). With **Add covers** on (the
M30's **General** tab), QueueSync puts the album's cover from Apple Music,
as a 640-pixel JPEG, inside the copy of each song that has no art of its
own. Songs with their own art are copied as they are, and your Mac's files
never change. If a song with its own art shows none, its art may be a PNG
or larger than 640 pixels.

When a song has lyrics inside it, the M30 shows the lyrics instead of the
cover.

---

## Folder order

The M30 plays the songs in a folder **in the order of their file names**.
QueueSync starts each name with its track number ("01 Title"), so an album
plays in order.

**Folders** are different: the M30 lists them **in the order they were
copied to the card**, not by name. So an album you add later shows up
**after** the ones already there. Mechen suggests FATSorter, a Windows
tool, to sort the card's folders by name.

---

## Audiobooks

Mechen's manual says the M30 plays audiobooks and **resumes** where you
were after you switch it off. But QueueSync's audiobooks come from Apple
Books, which keeps them as `.m4b` files, and Mechen's manual doesn't list
that format (AAC, the sound inside, plays in mono only). Until that's
settled, QueueSync doesn't sync audiobooks to the M30.

---

## Connect your player

1. Put a microSD card in your M30, then turn it on.
2. Connect the M30 to your Mac with its USB cable (micro-USB on older
   units, USB-C on newer ones).
3. Your Mac shows the card as a drive. If it doesn't, unplug the M30 and
   hold **Play/Pause** while you plug it in again, as Mechen suggests.
4. When you're done, eject the card before you unplug the M30.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music** and its own **.queuesync**
folder; leave that folder, it's how QueueSync knows what it
put on the card. A firmware file, **MECHEN_M30.HEX**, is left alone too.

---

## Update the library on your player

Eject the card and unplug the M30 when QueueSync is done. Mechen's manual
doesn't say how the M30 updates its library. **Folder view** lists the
folders on the card; new albums show up after the folders already there
(see **Folder order** above).

---

## Card format

QueueSync never erases or formats a card. If it says the M30's card is in
a format the M30 can't read, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** On the M30, choose **Format device** in its settings.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
