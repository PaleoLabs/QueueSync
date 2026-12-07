# Shanling M0 Pro

QueueSync knows the **Shanling M0 Pro** on Shanling's own firmware (MTouch,
the same family as the Shanling Q2's). It syncs **music** (MP3, AAC, FLAC, WAV and AIFF),
**playlists** and **album covers** inside your songs to the M0 Pro's
**microSD card**. Audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the M0 Pro comes from Shanling's firmware notes and
reviews, not yet from a real M0 Pro.

---

## Before you start

The M0 Pro has no built-in memory: put a microSD card in before you start
(Shanling formats its cards exFAT). QueueSync can't recognize the M0 Pro when
you connect it, so the first time, choose **Shanling M0 Pro** under
**Player** in the setup window.

Apple Lossless isn't in the M0 Pro's list of formats, so QueueSync doesn't
copy Apple Lossless songs; the Music tab lists them under **can't be
synced**. Turn on **Convert songs the M0 Pro can't play** (its **General**
tab) to send them as FLAC instead: lossless, with their tags and cover.
FLAC is chosen for you; AAC (smaller) is in the same menu.

The M0 Pro doesn't keep your place in each book or episode, so audiobooks and
podcasts aren't synced, and it has no photo viewer.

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
never changes anything outside **Music**, **_explaylist_data** and its own
hidden **.queuesync** folder.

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
