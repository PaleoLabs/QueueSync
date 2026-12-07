# Snowsky Echo Nano

QueueSync knows the **Snowsky Echo Nano** on its own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) to the Echo Nano's **microSD card**.
Its built-in memory, album covers, playlists, audiobooks and podcasts
aren't synced yet.

What QueueSync knows about the Echo Nano comes from FiiO's firmware notes,
specifications and FAQ (Snowsky is FiiO's brand) and reviews, not yet from
a real Echo Nano.

---

## Before you start

QueueSync syncs **only the card**: put a microSD card in before you start.
FiiO says the Echo Nano reads cards up to 256 GB, formatted FAT32 or
exFAT, not NTFS. QueueSync can't recognize the Echo Nano when you connect
it, so the first time, choose **Snowsky Echo Nano** under **Player** in
the setup window.

Songs in a format QueueSync doesn't send to the Echo Nano (Apple Lossless
and AIFF) aren't copied; the Music tab lists them under **can't be
synced**. Turn on **Convert songs the Echo Nano can't play** (its
**General** tab) to send them as FLAC instead: lossless, with their tags.
FLAC is chosen for you; AAC (smaller) is in the same menu.

The Echo Nano has a tiny 0.91-inch screen, and nothing FiiO publishes
says it shows album art, so QueueSync adds no covers. It reads M3U
playlists from firmware V2.0.0, but how they must be written isn't
documented, so QueueSync doesn't sync playlists yet. It doesn't keep your
place in each book or episode, so audiobooks and podcasts aren't synced
either.

---

## Connect your player

1. Put a microSD card in your Echo Nano, then turn it on.
2. Connect the Echo Nano to your Mac with its USB-C cable. It must be in
   **USB data** mode, not **USB DAC**.
3. If your Mac shows two drives, the Echo Nano's built-in memory and the
   card, QueueSync uses the card.
4. When you're done, eject its drives before you unplug the Echo Nano.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Echo Nano, try another cable: a charge-only
cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names, so the Echo Nano plays an
album in order. It never changes anything outside **Music** and its own
hidden **.queuesync** folder. QueueSync also removes the hidden "._" files
macOS makes next to the files it copies.

---

## Update the library on your player

How the Echo Nano updates its library after a sync isn't documented. If
new music doesn't show, refresh its media library, or restart it.
