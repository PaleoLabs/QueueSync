# Shanling Q2

The Shanling Q2 runs **Shanling's own firmware** (stock) or **Q2 Pod**, a
community firmware that looks like an iPod. QueueSync syncs music, playlists
and album covers to both. On Q2 Pod it also syncs audiobooks, podcasts and
photos, and refreshes Cover Flow. It can install and update either firmware,
and back up Q2 Pod's data.

The [user guide](../../USER_GUIDE.md) uses a Q2 in its examples. This page
has what only the Q2 does.

---

## Connect your Q2 (USB Storage)

1. Turn on your Q2.
2. Swipe **down** from the top of the Q2's screen to open the quick-access menu.
3. Set the USB switch to **USB Storage** (not USB Audio or USB DAC).
4. Connect the Q2 to your Mac with its USB-C cable.

The Q2's microSD card appears on your Mac like a USB stick. You can also put
the card in a card reader instead.

> **Tip:** Only insert or remove the microSD card while the Q2 is fully shut
> down (not just asleep), or the card can be damaged.

The card must be formatted **exFAT** or **FAT32** (Shanling prefers exFAT)
on a **Master Boot Record** partition table. New cards usually are. If your
card uses another scheme (such as the GUID Partition Map Disk Utility may
pick), QueueSync shows a grey note on the Q2's General tab: the scheme
hasn't been checked on a real Q2 yet. QueueSync never erases or formats a
card itself; [Card format](#card-format) explains how to fix one.

The Q2 also expects that one volume to be the only thing on the card and to
fill it. A card reused from a Raspberry Pi (or another Linux computer) needs
erasing too: it is Master Boot Record, but macOS shows only its small boot
partition (often named **bootfs**), and the rest of the card is a Linux
partition neither your Mac nor the Q2 can use. If a card has any other
partition, of any format or size, or its volume leaves part of the card
unused, the "Is this your Shanling Q2?" window says so ("This card has
another partition (124.4 GB) that the Q2 can't use. Only 534.8 MB of the
card's 124.95 GB can hold music."), with a **How to Fix This** link to
[Card format](#card-format). Pressing Return then chooses **Later**;
**Continue Anyway** is still there if you mean to use the card as it is.

Through the Q2's USB cable the card's partitions can't be seen (the Q2 shows
the Mac only the card's volume), so QueueSync only checks them when the card is
in a card reader. The one thing it can see through the cable is that a card
was erased that way: it then says **This card was erased through the Q2's
cable**, since the Q2 can't read such a card.

---

## Update the library on your Q2

After every sync, your Q2 needs to scan the card before new music shows up.
The Sync Complete window lists the steps that apply to that sync: the
playlist step only when playlists are ready to import, and the Cover Flow
step only when covers changed.

1. Eject the card in QueueSync, then unplug the Q2 (with a card reader, put the
   card back in the Q2).
2. On the Q2:

| Firmware | Steps |
| --- | --- |
| **Q2 Pod** | **Library › Update Library › Scan music now** |
| **Shanling stock** | **Local Songs › Update Library › Scan music now** |

3. To bring in your playlists:

| Firmware | Steps |
| --- | --- |
| **Q2 Pod** | **Library › Playlists › Import** (in the Classic theme, under **Select Playlists…**) |
| **Shanling stock** | Open **Playlists** and choose **Import** |

Importing a playlist with the same name replaces the old one. The Q2 keeps up
to 100 playlists.

**Importing takes a while.** The Q2 reads every song in every playlist and
shows no progress while it does, so big playlists can look frozen for
several minutes. Leave it until it finishes.

4. If album covers changed, on **Q2 Pod** only: choose **System settings ›
   Display › Coverflow › Refresh Coverflow**, then open **Cover Flow**. The
   covers rebuild when it opens. Refresh Coverflow also redoes the album
   covers in Library.

## Songs under Unknown Artist

On **Q2 Pod**, some older MP3s show under **Unknown Artist**, show their
file name instead of their title, or land in an album called **Songs**,
even though Music shows them right. It hasn't been checked on Shanling's
stock firmware.

These are usually old iTunes rips with **ID3v2.2** tags. In those tags the
Q2 reads only what comes before the album cover: details stored after the
cover are never read. It depends on how each file's tag is laid out, so two
songs from the same album can behave differently. Newer tags (v2.3 and
v2.4) can do the same when they hold an empty entry: the Q2 stops reading
at it.

**To fix it:** in Music, select the songs (or all your MP3s, which does no
harm) and choose **File › Convert › Convert ID3 Tags…**, then **v2.3**.
Sync, then scan the library on the Q2. If a song still shows wrong, its tag
has an empty entry that converting keeps: convert that song to **None**,
then to **v2.3**, and sync again. This can drop the song's album cover; if
it's gone, paste it back in the song's **Get Info › Artwork** before you
sync.

---

## Firmware: install, switch and update

QueueSync can put **Q2 Pod** or **Shanling's stock firmware** on your card, so
you can switch between them or update. Open your Q2's **General** tab and
click **Install Firmware…** (or choose **Player › Install Firmware…**).

1. Pick **Q2 Pod** or **Shanling (stock)**. The firmware your Q2 runs now
   (as set on its General tab) is picked to start with, to update it; pick
   the other to switch.
   - **Q2 Pod:** QueueSync shows the latest release on GitHub.
   - **Shanling (stock):** QueueSync shows the stock firmware saved on your Mac,
     if any. To get it (or a newer version), open Shanling's download page,
     download the zip, and click **Choose File…** (or drop the zip or
     `update.tar` onto the window). QueueSync doesn't read Shanling's page
     itself, as it can change at any time.
2. Click **Download and Copy to Card** (Q2 Pod) or **Copy to Card** (stock).
   QueueSync checks it's genuine Shanling Q2 firmware of the kind you picked
   (Q2 Pod must also match GitHub's checksum), makes sure the card has room
   (about twice the file, as the Q2 unpacks it next to itself), and copies
   it to the card as `update.tar`. Your music isn't touched.
3. Follow the steps it shows: eject (if the card is in a card reader, put it
   back in the Q2), make sure the Q2 is charged, then on the Q2 choose
   **System settings › System Update › TF card update** and confirm. Leave
   the card in until the Q2 restarts by itself.
4. Next time you connect the Q2, QueueSync asks **Did the Firmware Update
   Finish?** Click **Yes, It's Updated** to switch its settings to the new
   firmware (and remove the leftover `update.tar`), **Not Yet** to be asked
   again the next time you plug it in, or **Don't Install It** to remove the file. The card can't tell
   QueueSync which firmware is installed, which is why it asks.

If Q2 Pod's download can't be found, download it yourself and click **Choose
File…**, or drop the file onto the window. It's checked the same way.

### Keeping a way back to stock

QueueSync can't copy firmware off the Q2, and Shanling's page may change or
remove a version. So QueueSync keeps a copy of the latest stock firmware it
has checked (from a file you chose, or one it put on the card) on your Mac,
and **Shanling (stock)** uses that copy.

Before Q2 Pod goes on the card with no stock copy saved, the window asks you
to save one first: open Shanling's download page, download the zip, and click
**Choose Stock File…**. QueueSync checks it and saves it; nothing goes on the
card yet. Then click **Continue to Q2 Pod**. You can click **Skip**, but you
may not be able to go back to Shanling's firmware later. Check **Don't ask
again for this Q2** before **Skip** to stop the question for that Q2: Q2 Pod
installs and updates then go straight ahead. It's asked here, when you
install Q2 Pod, whichever firmware you chose when you set the Q2 up.

Your Q2's **General** tab, under **Firmware Updates**, shows the saved copy,
with **Show in Finder** and **Delete…**. With none saved, it says so; if you
turned the question off, click **Ask Again** there to turn it back on.

If the Q2 won't start up after an update, see Q2 Pod's
[restoring stock firmware](https://github.com/DiamondBond/q2-pod#restoring-stock-firmware)
instructions.

### Update notices

**Q2 Pod:** on your Q2's **General** tab, under **Firmware Updates**, turn on
**Check GitHub for new firmware releases**. It's one switch for every player on
your Mac whose firmware QueueSync can check, so turning it on or off here does
the same on your other players. QueueSync checks at most once a day when your
Q2 connects (or when you click **Check Now**) and tells you about new
releases, with a link; the notification names the player. The release notes are under **Release Notes**,
closed until you click it, so they don't fill the tab. The page header also
says an update is available, on every tab; click it to come back here.

- QueueSync can't see which version your Q2 runs, so type it in under
  **Installed version** (on the Q2: **System settings › About**, shown as
  "CFW. Version"). Then it can tell you whether you're up to date.
- If you leave it blank, QueueSync tells you about each new release once; click
  **Dismiss** to hide it until the next one.
- Once **Update to …** has put a release on the card, it isn't offered again:
  until the Q2 installs it, the status says it's already on the card, under the
  line saying how to install it on the Q2.

- When a new release is out, click **Update to …** to put it on the card.

**Shanling stock:** QueueSync doesn't check for new stock firmware. Under
**Firmware Updates**, **View Shanling's Download Page** shows the latest
version; compare it with yours (on the Q2: **System Setting › About**), and
to install it, download it and use **Install Firmware…**. Your Q2 can also
check by itself: **System Setting › System Update › Network update**.

**Player › Check for Firmware Updates** checks GitHub for Q2 Pod, even with
automatic checking off. It's dimmed on a Q2 that runs stock firmware.
While the other firmware is on the card and you haven't said whether the Q2 installed it, it's dimmed: answer **Did the
Firmware Update Finish?**, or click **Mark as Installed** or **Remove from
Card** on the General tab.

---

## Back up Q2 Pod's data

> **Not yet tested on a real Q2.** Back up and restore pass their unit tests,
> but haven't been tried on a device yet. Treat them as experimental, and
> please report anything odd with **Help › Report a Problem…**.

Q2 Pod keeps some of your data on the card: song ratings, listens waiting to
be scrobbled, scrobbling and radio settings, EQ presets, custom App Store
sources and Rockbox settings. On your Q2's **General** tab, under **Q2 Pod
Data**, click **Back Up Now** to copy them to the backup folder:
**Downloads › QueueSync Backups** unless you click **Change…** next to
**Backup folder** and choose another (one folder for all your Q2s; not your
Music folder or the card). **Use Default** goes back to Downloads. If the
folder you chose is on a drive that isn't connected, Back Up Now waits until
it is (or until you choose another). To put them on a card (for example a new one), click
**Restore…**, choose a backup and what to restore, then restart the Q2.
Both are also in the **Player** menu. **Show in Finder**, next to **Backup
folder**, opens the folder with your backups.

- Restoring **Listens not yet scrobbled** is off by default: those listens
  may already have been sent, and would be sent twice.
- The Q2's own settings are stored inside the Q2, not on the card, so a
  Mac can't back them up. A firmware update doesn't touch the card.

---

## Card format

QueueSync never erases or formats a card. If it says the Q2's card is in a
format the Q2 can't read, isn't on the partition scheme the Q2
expects, or leaves part of the card unused, this is how to fix it.

**Formatting erases everything on the card.** Copy anything you want to
keep off it first. On Q2 Pod that includes its own data on the card: see
[Back up Q2 Pod's data](#back-up-q2-pods-data).

**The maker's way.** We haven't found a format option for the Q2 in Shanling's own
documents (its quick start guide says nothing about formatting). If the Q2's settings have one, use it: the player
makes the card the way it reads it best. Shanling prefers **exFAT**.

**If the player can't format it: Disk Utility on your Mac.** The same warning applies.
Put the card in a card reader first: some players can't read a card that was
erased through their cable.

1. Open **Disk Utility** and choose **View › Show All Devices**.
2. Select the card itself (the device above its volume), not the volume.
3. Click **Erase**, choose Format **ExFAT** (or **MS-DOS (FAT)**) and Scheme **Master Boot Record**, then click
   **Erase**.

Reconnect the card afterwards: QueueSync asks about it as a new card, then
syncs your music back.

Is your card from Q2 Sync? See
[Coming from Q2 Sync](../../USER_GUIDE.md#coming-from-q2-sync) for the other
steps.

The Master Boot Record scheme hasn't been checked on a real Q2 yet, so a
card on another scheme gets a grey note, not a warning: if your Q2 plays
the card, there's nothing to fix.
