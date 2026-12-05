# Snowsky Disc

QueueSync knows the **Snowsky Disc** on its own firmware. It syncs
**music** (MP3, AAC and WAV) to the Disc's **microSD card**, with a
cover picture in each album folder. Playlists, audiobooks and podcasts
aren't synced yet.

What QueueSync knows about the Disc comes from FiiO's firmware notes and
quick start guide (Snowsky is FiiO's brand) and users' reports, not yet
from a real Disc.

---

## Before you start

The Disc plays music from its microSD card: put a card in before you
start. QueueSync can't recognize the Disc when you connect it, so the
first time, choose **Snowsky Disc** under **Player** in the setup window.

Songs in a format QueueSync doesn't send to the Disc (Apple Lossless and
AIFF) aren't copied; the Music tab lists them under **can't be synced**.

The Disc reads M3U playlists from firmware V2.40, but how they must be
written isn't documented, so QueueSync doesn't sync playlists yet. It
doesn't keep your place in each book or episode, so audiobooks and
podcasts aren't synced either.

---

## Album art

The Disc shows the album art inside your song files, and from firmware
V2.57 it also reads cover pictures next to them. QueueSync puts a
600-pixel **folder.jpg** in each album folder, so albums whose songs have
no art of their own get a cover too. The file name comes from another
sync app, not from FiiO: if the Disc ignores it, the art inside the songs
still shows.

---

## Connect your player

1. Put a microSD card in your Disc, then turn it on. Check that
   **Settings → Working Mode** is **Pure music mode**, not **USB DAC
   mode**.
2. Connect the Disc to your Mac with its USB-C cable. If it asks, choose
   **storage**, not **USB DAC**.
3. If your Mac shows two drives, QueueSync uses the card.
4. When you're done, eject the card before you unplug the Disc.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Disc, check its working mode, and try
another cable: a charge-only cable won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names. It never changes anything
outside **Music** and its own hidden **.queuesync** folder, and leaves the
**Playlists** folder alone, which the Disc may use for its own
playlists. QueueSync also removes the hidden "._" files macOS makes next
to the files it copies.

---

## Update the library on your player

After a sync, update the music library on the Disc, as its guide says to
after adding music.
