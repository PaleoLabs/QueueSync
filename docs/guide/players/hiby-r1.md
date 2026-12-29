# HiBy R1

QueueSync knows the **HiBy R1**, on HiBy's own firmware or on **Sonix**, the
community firmware. You choose which when you set up the card (see
[First launch](../../USER_GUIDE.md#2-first-launch)). It syncs music,
playlists, album covers and audiobooks to both; podcasts sync only to an
R1 running Sonix.

---

## Connect your R1

1. Turn on your R1.
2. On HiBy's firmware, choose **System › USB working mode › Device**. Your
   Mac can only use the R1 on HiBy firmware **1.2 or later**: update it
   first if it's older.
3. Connect the R1 to your Mac with its USB-C cable.
4. If your Mac doesn't see the R1, restart the R1 and connect it again.
   This happens on Sonix 1.3.3.

You can also put the R1's microSD card in a card reader, which is faster.
Only take the card out while the R1 is turned off. The card must be
**exFAT** (HiBy recommends it for Macs) or **FAT32**, on any partition
scheme. As with the Q2, the R1's cable shows your Mac only the card's
volume.

QueueSync doesn't change anything in the card's hidden `.local` folder,
where Sonix keeps its library, or the R1's own folders and files (such as
`Playlist`, `Ebook`, `PEQ`, `Games` and `r1.upt`). Audiobooks go in
`Audiobooks` on either firmware; podcasts sync only to an R1 running Sonix,
into `Podcast`.

**Audiobooks on HiBy's firmware:** HiBy added `.m4b` audiobook files in
firmware 1.4, but its firmware has no audiobook section: books show up
with your music, in the library and in shuffle. HiBy's **Power-off memory playback**
picks up the last thing you played after you switch the R1 off; it keeps
one place for the whole player, not one for each book. Sonix keeps your
place in each book.

---

## Update the library on your R1

After every sync, the R1 needs to find the new music. The Sync Complete
window shows these steps too.

- **Sonix:** restart the R1 after every sync. Until it restarts, it can
  keep showing what was on the card before the sync, and a playlist you
  changed comes in with its old songs. After it starts, it checks the
  card in the background (**Detect changes**), with an icon beside the
  volume in the status bar, which can take a few minutes. If your changes
  still don't show, open **Music**, tap the gear icon and choose **Scan
  options › Rescan whole library**. New audiobooks need a scan of their
  own: open **Audiobooks**, tap the gear icon and choose **Scan
  audiobooks**. Then, to bring in playlists, open
  **Music › Playlists** and tap the **Import** button at the top right
  (an icon, easy to miss). A playlist you already imported is marked ⚠
  and starts unselected: select it, tap **Import**, then **Overwrite**.
  Sonix 1.3.4 lists at most 24 playlists there, imported ones included.
  Updating the library doesn't import playlists.
- **HiBy's firmware:** the library should update by itself once the R1 is
  unplugged; the R1 may not show that it's doing it. If new music doesn't
  appear, open **Music**, tap the gear icon and choose **Update
  database**. Then, to bring in playlists, open **Music**, tap the folder
  with a star at the top right (beside the gear), open **Playlists** and
  choose **Load playlist**. The R1 asks about each playlist it already
  has: choose **Overwrite** for one you changed, or **Skip** to leave it
  as it is. Until you do this, new playlists don't show and changed ones
  keep their old songs.

  The R1 keeps the playlists you've loaded in its own memory, not on the
  card, so they're still listed after you swap cards or take a playlist
  off the card. Delete the ones you don't want on the R1.

Playlists go in the card's `playlist_data` folder on both firmwares, so a
card works on either. The R1 keeps the playlists you make on it there too;
QueueSync only ever replaces the ones it wrote.

---

## Firmware: install, switch and update

QueueSync can put **Sonix** or **HiBy's stock firmware** on your card, so you
can switch between them, or install the latest Sonix. Open your R1's
**General** tab and click **Install Firmware…** (or choose **Player › Install
Firmware…**).

1. Pick **Sonix** or **HiBy (stock)**. The firmware your R1 runs now (as set
   on its General tab) is picked to start with; pick the other to switch.
   - **Sonix:** QueueSync shows the latest release on GitHub.
   - **HiBy (stock):** HiBy offers its firmware only through Baidu Netdisk
     (on its Chinese site), so
     QueueSync uses stock **1.6** from a
     [community copy on GitHub](https://github.com/mbodenham/hiby-r1-sdk/tree/main/1.6).
     QueueSync confirms it's legitimate: it accepts the file only when its
     checksum is the known one for 1.6. With no copy saved yet, click **Download HiBy's
     Firmware**: QueueSync downloads `r1.upt`, checks it and saves it on
     your Mac. Or download it yourself and click **Choose File…** (or drop
     it onto the window).
2. Click **Download and Copy to Card** (Sonix) or **Copy to Card** (stock).
   An R1 update file carries no version, so QueueSync accepts it only when
   its checksum matches: GitHub's for the Sonix release, or the known one
   for stock 1.6. Any other file is refused, even a genuine one, and you can
   copy it to the card yourself as `r1.upt`. QueueSync also checks the
   file's pieces, and that it isn't for another HiBy player, then copies it
   to the card as `r1.upt`. Your music isn't touched.
3. Follow the steps it shows: eject (if the card is in a card reader, put it
   back in the R1), charge the R1 to at least **30%**, then on the R1 choose
   **Settings › System › Update firmware › From SD card** on Sonix, or
   **System › Firmware update › TF card upgrade** on HiBy's firmware, and
   confirm. Leave the card in until the R1 restarts by itself.
4. Next time you connect the R1, QueueSync asks **Did the Firmware Update
   Finish?** Click **Yes, It's Updated** to switch its settings to the new
   firmware (and remove the leftover `r1.upt`), **Not Yet** to be asked
   again the next time you plug it in, or **Don't Install It** to remove the file.

If the R1 won't start after an update: with the R1 off, hold play/pause and
power to start the update from the card.

### Keeping a way back to stock

QueueSync can't copy firmware off the R1, and the community copy may go
away. So QueueSync keeps a checked stock file on your Mac, and **HiBy
(stock)** uses that copy. Before Sonix goes on the card with no stock copy
saved, the window asks you to save one first: click **Download HiBy's
Firmware** and QueueSync downloads stock 1.6, checks it against the known
checksum and saves it; nothing goes on the card yet. **Choose Stock File…**
saves a copy you downloaded yourself. Then click **Continue to Sonix**. You
can **Skip** it, or stop the question for this R1, as on the Q2 (see
[Keeping a way back to stock](shanling-q2.md#keeping-a-way-back-to-stock)).
It's asked whichever firmware you chose when you set the R1 up. Your R1's
**General** tab, under **Firmware Updates**, shows the saved copy.

### Updates

QueueSync doesn't tell you about new Sonix releases: Sonix updates itself
over Wi‑Fi. **Install Firmware…** always offers the latest Sonix release.
HiBy's own firmware has no downloads QueueSync can check.

---

## Card format

QueueSync never erases or formats a card. If it says the R1's card is in a
format the R1 can't read, isn't on the partition scheme the R1
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** HiBy's guide doesn't give a format option on the R1:
it says to format the card as **exFAT** on a computer, which is the Disk
Utility step below.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
