# Snowsky Echo

QueueSync knows the **Snowsky Echo** on its own firmware. It syncs
**music** (MP3, AAC and WAV) to the Echo's **microSD card**. Its built-in
memory, playlists, audiobooks and podcasts aren't synced yet.

What QueueSync knows about the Echo comes from FiiO's firmware notes and
quick start guide (Snowsky is FiiO's brand) and users' reports, not yet
from a real Echo.

---

## Before you start

The Echo has built-in memory and a microSD card slot. For now QueueSync
syncs **only the card**: put a card in before you start. QueueSync can't
recognize the Echo when you connect it, so the first time, choose
**Snowsky Echo** under **Player** in the setup window.

Songs in a format QueueSync doesn't send to the Echo (Apple Lossless and
AIFF) aren't copied; the Music tab lists them under **can't be synced**.

The Echo reads M3U playlists from firmware V2.0.0, but how they must be
written isn't documented, so QueueSync doesn't sync playlists yet. It
doesn't keep your place in each book or episode, so audiobooks and
podcasts aren't synced either.

---

## Album art

The Echo shows the album art inside your song files. QueueSync doesn't
add separate cover files for it. Users report that the Echo shows art
only in songs whose tags are saved as **ID3v2.3**, not ID3v2.4. If a song
shows no art, save its tags as ID3v2.3 in a tag editor.

---

## Connect your player

1. Put a microSD card in your Echo, then turn it on.
2. Connect the Echo to your Mac with its USB-C cable. If it asks, choose
   **data transfer**, not **USB DAC**.
3. Your Mac shows two drives: the Echo's built-in memory and the card.
   QueueSync uses the card.
4. When you're done, eject both drives before you unplug the Echo.

You can also put the card in a card reader. Only take it out while the
player is turned off.

If your Mac doesn't show the Echo, try another cable: a charge-only cable
won't work.

QueueSync puts music in **Music**, one folder per artist and album, with
track numbers at the start of the file names, so the Echo plays an album
in order. It never changes anything outside **Music** and its own hidden
**.queuesync** folder. QueueSync also removes the hidden "._" files macOS
makes next to the files it copies.

---

## Update the library on your player

How the Echo updates its library after a sync isn't documented. If new
music doesn't show, refresh the media library from **File Browser**, or
restart the Echo.
