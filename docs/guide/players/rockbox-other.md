# Other Rockbox player

QueueSync knows any music player running **Rockbox**, the open-source
firmware, even a model it has no page for. It syncs music, playlists, album
covers, audiobooks and podcasts. QueueSync doesn't install or update
Rockbox: install it with Rockbox Utility first.

Players with their own page are recognised as themselves:
[Sansa Clip+](sansa-clip-plus.md), [Sansa Clip Zip](sansa-clip-zip.md),
[iPod (5th generation)](ipod-video.md), [iPod classic](ipod-classic.md),
[iPod mini](ipod-mini.md) and
[HiFi Walker H2 / Surfans F20](hifiwalker-h2.md). Any other player on
Rockbox shows up as **Other Rockbox player**.

What QueueSync knows here comes from Rockbox's documentation and source,
not from a device. Some things differ by model, so QueueSync plays safe:
album covers are sized for a small colour screen (240 pixels), and it never
suggests erasing the player's disk, because some players (iPods) keep their
startup files on a hidden part of it.

---

## Connect your player

1. Turn on your player (running Rockbox).
2. Connect it to your Mac with its USB cable. Rockbox shows a USB screen.
3. Your Mac shows the player's built-in memory, and its card as a second
   disk if it has one.

Rockbox names a memory card "SD Card Slot", so QueueSync tells the card
from the built-in memory by itself. If it can't, the setup sheet asks which
one you're setting up. You can also put the card in a card reader: only
take it out while the player is turned off.

QueueSync puts music in **Music**, playlists in **Playlists**, audiobooks
in **Audiobooks** and podcasts in **Podcasts**. It never changes Rockbox's
own hidden `.rockbox` folder (themes, settings, the database) or
**Recordings**.

---

## Update the database on your player

New music shows in Rockbox's **Files** straight away. To see it in
**Database** (by artist, album and so on), choose **Settings › General
Settings › Database › Update Now** after a sync, or turn on **Auto Update**
there once to update it each time the player starts. The first time, choose **Initialize Now** instead: Update Now
does nothing until the database exists. The Sync Complete window shows this step too.

Playlists are `.m3u8` files in **Playlists**: open one from **Files**.
There's nothing to import. Rockbox's playlist viewer lists songs by file
name ("02 Sledgehammer"). To see titles instead, try **Settings › General
Settings › Playlists › Playlist Viewer Settings › Track Display** (its
choices differ between Rockbox versions).

**Album covers** are saved as `cover.jpg` in each album's folder. They show
in Now Playing when your player's screen and Rockbox theme show album art.
A player without album art ignores them.

**Audiobooks and podcasts:** for the player to keep your place in each
file, turn on **Settings › General Settings › Automatic Resume**. To keep
your place when one file runs into the next, set **Resume on automatic
track change** to **In custom directories only** and enter
`/Audiobooks:/Podcasts`. Automatic Resume needs the database.

---

## Card format

QueueSync never erases or formats a card. If it says the player's card is in a
format the player can't read, isn't on the partition scheme the player
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first. On some players Rockbox itself is on the card (its hidden `.rockbox`
folder): formatting removes it, and you install it again with Rockbox
Utility.

**The maker's way.** Rockbox has no format option. Some players' own
firmware has one: see your player's manual and Rockbox's manual for it.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **MS-DOS (FAT)** and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.
