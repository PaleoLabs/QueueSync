# Surfans F28

QueueSync knows the **Surfans F28** on Surfans's own firmware. It syncs
**music** and **album covers** to the F28's **microSD card**. Playlists,
audiobooks, podcasts and photos aren't synced.

What QueueSync knows about the F28 comes from Surfans's user manual, not
yet from a real F28.
If something here is wrong on your F28, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts
for more than a manual.

---

## Before you start

The F28 keeps music only on its microSD card, up to 512 GB: put a card in
before you start, formatted exFAT or FAT32 (your Mac can't write NTFS).
QueueSync can't recognize the F28 when you connect it, so choose it in the
setup window the first time.

It plays MP3, AAC, WAV and AIFF, and FLAC. Surfans's manual doesn't name
Apple Lossless, so turn on **Convert songs the F28 can't play** to bring
your Apple Lossless songs: FLAC is chosen for you, which keeps them
lossless.

The F28 shows the album art inside each song, so with **Add covers** on,
QueueSync puts the album's cover inside songs that have none of their own.

You make playlists on the F28 itself; its manual doesn't say how playlist
files are written, so QueueSync doesn't sync playlists yet and leaves the
F28's own **playlist_data** folder alone. Surfans' manual doesn't mention
audiobooks or podcasts (its e-books are text only), so QueueSync doesn't
sync them. It has no photo viewer.

---

## Connect your player

1. Put a microSD card in your F28, then turn it on.
2. On the F28, open **System settings › USB Mode** and choose **Storage**
   (not DAC or charging only).
3. Connect the F28 to your Mac with its USB-C cable.
4. When you're done, eject the card before you unplug the F28.

You can also put the card in a card reader, which is faster. Only take the
card out while the F28 is turned off.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside that and its own hidden **.queuesync**
folder.

---

## Update the library on your player

With **Scan Mode** set to **Automatic**, the F28 scans the card by itself
once it's unplugged. If new music doesn't appear, choose **Scan songs** on
its home screen.

---

## Card format

QueueSync never erases or formats a card. If it says the F28's card is in a
format the F28 can't read, or leaves part of the card unused, this is how
to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** Surfans's manual doesn't say how to format the card,
so use Disk Utility on your Mac.

**Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
