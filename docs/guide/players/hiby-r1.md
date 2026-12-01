# HiBy R1

QueueSync knows the **HiBy R1**, on HiBy's own firmware or on **Sonix**, the
community firmware. You choose which when you set up the card (see
[First launch](../../USER_GUIDE.md#2-first-launch)). It syncs music,
playlists and album covers to both; audiobooks and podcasts sync only to an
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
`Playlist`, `Ebook`, `PEQ`, `Games` and `r1.upt`). Audiobooks and podcasts
sync only to an R1 running Sonix, into `Audiobooks` and `Podcast`.

---

## Update the library on your R1

After every sync, the R1 needs to find the new music. The Sync Complete
window shows these steps too.

- **Sonix:** restart the R1 after every sync. Until it restarts, it can
  keep showing what was on the card before the sync, and a playlist you
  changed comes in with its old songs. After it starts, it checks the
  card in the background (**Detect changes**), with an icon beside the
  volume in the status bar, which can take a few minutes. If your changes still don't show, open **Music**, tap the gear
  icon and choose **Scan options › Scan music library**. Then, to bring in playlists, open
  **Music › Playlists** and tap the **Import** button at the top right
  (an icon, easy to miss). A playlist you already imported is marked ⚠
  and starts unticked: tick it, tap **Import**, then **Overwrite**.
  Updating the library doesn't import playlists.
- **HiBy's firmware:** the library updates by itself once the R1 is
  unplugged. If new music doesn't appear, open **Music**, tap the gear
  icon and choose **Update database**. The R1 reads the playlists in
  `playlist_data` itself.

Playlists go in the card's `playlist_data` folder on both firmwares, so a
card works on either. The R1 keeps the playlists you make on it there too;
QueueSync only ever replaces the ones it wrote.
