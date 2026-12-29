# HiBy R3 Pro II

QueueSync knows the **HiBy R3 Pro II**, on HiBy's own firmware or on
**Sonix**, the community firmware. You choose which when you set up the card.
It syncs **music**, **playlists** and **album covers** to the R3 Pro II's
**microSD card** on both; **audiobooks** and **podcasts** sync only to an
R3 Pro II running Sonix. Photos aren't synced.

What QueueSync knows about the R3 Pro II comes from HiBy's user guide,
specifications, firmware notes and FAQ, and from Sonix's documentation and
source, not yet from a real R3 Pro II. It runs on the same platform as the
HiBy R1, so it syncs the way the R1 does.

---

## Before you start

The R3 Pro II keeps music only on its microSD card: put a card in before you
start, formatted exFAT or FAT32 (your Mac can't write NTFS). QueueSync recognizes it when you connect it.

It plays all five formats Apple's apps give (MP3, AAC, Apple Lossless,
WAV and AIFF), and FLAC. HiBy says its library holds about 5,800 songs on
its firmware.

HiBy doesn't mention audiobooks or podcasts on its own firmware, so they
need Sonix. Neither firmware has a photo library.

---

## Sonix

QueueSync doesn't install Sonix on the R3 Pro II. Install it yourself, as
[Sonix's page](https://github.com/Tartarus6/sonix-player#install) describes,
and take care to use the R3 Pro II's file: the player doesn't check which
player an update is for. That page also says how to go back to HiBy's
firmware. The **Audiobooks** and **Podcasts** tabs link to it, too.

When the card is already set up, choose **Sonix** under **Firmware** on the
player's **General** tab once it's installed. Then choose your audiobooks and
podcasts on their tabs.

---

## Connect your player

1. Put a microSD card in your R3 Pro II, then turn it on.
2. On HiBy's firmware, choose **System › USB working mode › Device**.
3. Connect the R3 Pro II to your Mac with its USB-C cable.
4. If your Mac doesn't see the R3 Pro II, restart it and connect it again.

You can also put the card in a card reader, which is faster. Only take the
card out while the R3 Pro II is turned off.

QueueSync puts music in **Music**, one folder per artist and album, with a
500-pixel `cover.jpg` in each album folder, and playlists in
**playlist_data**. On Sonix, audiobooks go in **Audiobooks** and podcasts in
**Podcast**. It never changes anything outside those and its own
hidden **.queuesync** folder.

---

## Playlists

QueueSync writes your playlists as `.m3u` files in **playlist_data**, the
folder HiBy's players use, with song paths relative to that folder, as on
the R1. HiBy's FAQ also says a playlist with relative paths should sit
beside its songs, so this isn't yet checked on an R3 Pro II. If a playlist
doesn't show, load it from the R3 Pro II's playlist screen.

On Sonix, you import them: open **Music › Playlists** and tap the **Import**
button at the top right (an icon, easy to miss). A playlist you already
imported is marked ⚠ and starts unselected: select it, tap **Import**, then
**Overwrite**. Sonix 1.3.4 lists at most 24 playlists there, imported ones
included.

---

## Update the library on your player

- **HiBy's firmware:** with **Music update mode** set to **Automatic**, the
  R3 Pro II updates its library by itself once it's unplugged. HiBy says it
  starts on **Manual**. If new music doesn't appear, open Music's settings
  and choose **Update database**.
- **Sonix:** restart the R3 Pro II after every sync. It then checks the card
  in the background (**Detect changes**), which can take a few minutes. If
  your changes still don't show, open **Music**, tap the gear icon and choose
  **Scan options › Rescan whole library**. New audiobooks need a scan of
  their own: open **Audiobooks**, tap the gear icon and choose **Scan
  audiobooks**. Podcasts are under **Streaming › Podcasts**, on the **On the
  card** tab.

---

## Card format

QueueSync never erases or formats a card. If it says the R3 Pro II's card is in a
format the R3 Pro II can't read, isn't on the partition scheme the R3 Pro II
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first.

**The maker's way.** HiBy's guide doesn't give a format option on the
R3 Pro II: its USB guide formats the card as **exFAT** on a computer, which is
the Disk Utility step below.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
