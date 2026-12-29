# SanDisk Clip Sport

QueueSync knows SanDisk's **Clip Sport** on SanDisk's own firmware. It
syncs **music** (MP3, AAC and FLAC), **album covers** inside your songs
and **podcasts** to the Clip Sport's **built-in memory** and its **microSD
card**, each set up as its own drive. Playlists, audiobooks and photos
aren't synced.

SanDisk's other stock-firmware Clips have their own pages:
[SanDisk Clip Sport Plus](sandisk-clip-sport-plus.md) and
[SanDisk Clip Jam](sandisk-clip-jam.md).

What QueueSync knows comes from SanDisk's manual and owners' reports on
SanDisk's forum, not yet from a real Clip Sport. If something here is
wrong on yours, please say so on the player list's page on GitHub, with
what you saw: a real player's report counts for more than a manual.

---

## Before you start

QueueSync can't recognize the Clip Sport when you connect it, so the first
time, choose **SanDisk Clip Sport** under **Player** in the setup window.
The built-in memory, **CLIP SPORT**, is known by its name; the card is set
up as the Clip Sport's card.

SanDisk's manual lists **MP3**, **AAC** and **FLAC**, not WAV, Apple
Lossless or AIFF. Songs it can't play aren't copied; the Music tab lists
them under **can't be synced**. Turn on **Convert songs the Clip Sport
can't play** (its **General** tab) to send them as FLAC instead. An owner
saw AAC songs over about 17 minutes skipped.

SanDisk's manual says the **Books** menu plays only Audible audiobooks,
from the **Audible** folder, so QueueSync doesn't sync audiobooks. Playlist
files must sit in the same folder as their songs, which isn't how QueueSync
lays out music, so playlists aren't synced yet. The Clip Sport has no photo
viewer.

The card can be microSDHC up to 32 GB (SanDisk).

---

## Podcasts

QueueSync puts podcasts in **Podcasts**, one folder per show. Play them
from **Books** on the Clip Sport, where they're listed A to Z: it keeps
your place in each episode there, writing a small `.pos` file beside it.
It doesn't keep your place when you play them from **Folders**.

SanDisk's manual describes podcasts on the Clip Sport, but only owners
name the **Podcasts** folder, so the Podcasts tab says it's untested.

---

## Album art

With **Add covers** on (the Clip Sport's **General** tab), QueueSync puts
the album's cover from Apple Music, as a 400-pixel JPEG, inside the copy of
each song that has no art of its own. SanDisk's limit is 480 × 480 and
450 KB, but an owner saw art that big hang the player, so QueueSync stays
below it. Songs with their own art are copied as they are, and your Mac's
files never change.

---

## Connect your player

1. Put the microSD card in your Clip Sport before you connect it, if you
   use one.
2. Connect the Clip Sport to your Mac with its USB cable.
3. Your Mac shows **CLIP SPORT**, the built-in memory, and a second drive
   named after the card. QueueSync can sync to both.
4. When you're done, eject both drives before you unplug the Clip Sport.

You can also put the card in a card reader. Turn the Clip Sport off before
you take the card out.

QueueSync puts music in **Music**, one folder per artist and album, on each
drive. It never changes anything outside **Music**, **Podcasts** and its
own **.queuesync** folder; leave that folder, it's how QueueSync knows what
it put there. It never touches **Audible**, **Audiobooks** or **Playlists**.

---

## Update the library on your player

Eject both drives and unplug the Clip Sport when QueueSync is done. For
songs on the card, open **Card** on the Clip Sport and answer **Yes** when
it asks **Build database?**. Find podcasts under **Books**.

---

## Card format

QueueSync never erases or formats your card or the Clip Sport's memory. If
QueueSync says one is in a format the Clip Sport can't read, this is how to
fix it.

**Formatting erases everything on it.** Copy anything you want to keep off
it first.

**The maker's way.** SanDisk's manual says to format a card in the Clip
Sport. Choose **Settings › System Settings › Format** on the player and
confirm. **On a Mac:** Put the card in a card reader first: some players
can't read a card that was erased through their cable. In Disk Utility,
erase the card as **MS-DOS (FAT)**
with the **Master Boot Record** scheme.
