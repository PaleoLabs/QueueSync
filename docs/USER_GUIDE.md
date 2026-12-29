# QueueSync User Guide

QueueSync copies music from Apple Music on your Mac to your music player,
much like Finder used to sync an iPod. It knows the **Shanling Q2**, the
**HiBy R1**, iPods running Rockbox and many others (listed under **Players**
below), and you can describe most others that show up on your Mac as a
drive. Depending on the player and its firmware, it also copies
audiobooks from Apple Books, podcast episodes from the Podcasts app and
photos from your Photos library. This guide walks you through everything,
step by step. No technical knowledge needed. In the app, choose **Help ›
QueueSync Help** (**⌘?**) to read it; it works offline and matches your
version.

**What QueueSync can sync:** music stored as **local, DRM-free files** in the
Music app on your Mac, such as MP3, AAC, Apple Lossless (ALAC), WAV and AIFF
files you've ripped from CDs, bought (iTunes Store purchases have been
DRM-free since 2009) or downloaded. **It can't sync songs from an Apple Music
subscription**, even ones downloaded for offline listening, because Apple
protects them with DRM so they only play in Apple's apps. Songs that are only
in iCloud are skipped too. These are listed as "can't be synced".
On players that hold them (the Shanling Q2 on Q2 Pod, for example) it can
also sync downloaded, DRM-free audiobooks, downloaded podcast episodes, and
your photos and albums; each player's page says which (see
[Choose what to sync](#3-choose-what-to-sync)). Most audiobooks bought in
Apple Books and some paid podcast episodes are protected and can't be
synced, and video isn't synced from any app. QueueSync never imports files:
to put something on your player, add it to Music, Books, Podcasts or Photos
first.

**Android-based players:** take out the memory card and sync it in a card
reader. Syncing over the USB cable isn't supported yet. FiiO's,
HiBy's, Sony's, Shanling's, iBasso's, Astell & Kern's and Cayin's players, Innioasis's G3 and "Other Android player" have pages in the list below.

**The most important thing first:** QueueSync only *reads* your Apple Music
library, Apple Books, the Podcasts app and your Photos library. It never
changes, moves or deletes anything in them or their files. It only copies
**to** your player. Your libraries stay the source of truth, and the player
is simply one more device they sync to.

**Your player's page:** the chapters below use a Shanling Q2 in their
examples. Where they say "Q2", menus, buttons and columns show your
player's short name ("R1", say). What only one player does, such as how to
connect it and update its library, is on its own page under **Players**.

---

## Contents

1. [Connect your player](#1-connect-your-player)
2. [First launch](#2-first-launch)
3. [Choose what to sync](#3-choose-what-to-sync)
4. [Run a sync](#4-run-a-sync)
5. [Music that's only on the card](#5-music-thats-only-on-the-card)
6. [Update the library on your player](#6-update-the-library-on-your-player)
7. [Auto-sync](#7-auto-sync)
8. [Verify the card](#8-verify-the-card)
9. [Eject safely](#9-eject-safely)
10. [Frequently asked questions](#10-frequently-asked-questions)
11. [Keyboard shortcuts](#11-keyboard-shortcuts)
12. [Coming from Q2 Sync](#coming-from-q2-sync)

**Players**

- [Shanling Q2](guide/players/shanling-q2.md): connecting it, the card's
  format, updating its library, installing firmware, backing up Q2 Pod's
  data
- [HiBy R1](guide/players/hiby-r1.md): connecting it, HiBy's firmware and
  Sonix, updating its library, installing firmware
- [SanDisk Sansa Clip+](guide/players/sansa-clip-plus.md): Rockbox, its
  built-in memory and card, updating its database
- [SanDisk Sansa Clip Zip](guide/players/sansa-clip-zip.md): as the Clip+,
  plus album covers
- [iPod (5th generation)](guide/players/ipod-video.md): Rockbox, before you
  start, updating its database
- [iPod classic](guide/players/ipod-classic.md): as the iPod (5th
  generation), with Rockbox's own installer and flash-modded iPods
- [iPod mini](guide/players/ipod-mini.md): as the iPod (5th generation),
  with covers for its small grey screen
- [HiFi Walker H2 / Surfans F20](guide/players/hifiwalker-h2.md): its own
  firmware (music only) or Rockbox, its card, updating its library or database (also the AIGO Eros Q, Eros K, AGPTek H3)
- [Innioasis Y1](guide/players/innioasis-y1.md): its own firmware, music,
  audiobooks and covers inside the songs, connecting it
- [Innioasis Y2](guide/players/innioasis-y2.md): its own firmware, music,
  audiobooks and covers inside the songs on its built-in memory and card, connecting it
- [Snowsky Echo Mini](guide/players/snowsky-echo-mini.md): its own
  firmware, music on its card, album art, connecting it
- [Snowsky Echo](guide/players/snowsky-echo.md): its own firmware, music
  on its card, album art, connecting it
- [Snowsky Disc](guide/players/snowsky-disc.md): its own firmware, music
  and covers on its card, connecting it
- [Snowsky Echo Nano](guide/players/snowsky-echo-nano.md): its own
  firmware, music on its card, connecting it
- [Shanling M0 Pro](guide/players/shanling-m0-pro.md) and
  [Shanling M1 Plus](guide/players/shanling-m1-plus.md): Shanling's own
  firmware, music, playlists and covers inside the songs on the card,
  audiobooks on the M0 Pro, connecting them
- [HiBy R3 II (2025)](guide/players/hiby-r3ii-2025.md) and
  [HiBy R3 Pro II](guide/players/hiby-r3proii.md): HiBy's own firmware,
  music, playlists and covers on the card, connecting them; Sonix, with
  audiobooks and podcasts, on the R3 Pro II
- [TempoTec Variations V1](guide/players/tempotec-variations-v1.md),
  [TempoTec V3 Blaze](guide/players/tempotec-v3-blaze.md),
  [Hidizs AP80 Pro-X](guide/players/hidizs-ap80-pro-x.md),
  [Hidizs AP80 Pro Max](guide/players/hidizs-ap80-pro-max.md) and
  [Surfans F28](guide/players/surfans-f28.md): other makers' players on
  HiBy's software, music on the card (playlists and covers on most),
  connecting them
- [AiMoonsa B27](guide/players/aimoonsa-b27.md),
  [AGPTEK M3](guide/players/agptek-m3.md) and
  [Ruizu X02](guide/players/ruizu-x02.md): low-cost MP3 players on their
  own firmware, music on the card, connecting them
- [Fosi Audio DAP Neo](guide/players/fosi-dap-neo.md): its own firmware,
  music on its card, album art, connecting it
- [Sony Walkman](guide/players/sony-walkman.md): Sony's Walkmans before
  Android, music on the built-in memory and the card, playlists (untested),
  connecting it
- [Sony Walkman E390 series](guide/players/sony-walkman-e390.md): Sony's
  small-screen Walkmans, music on the built-in memory, connecting them
- [Cowon Plenue D2](guide/players/cowon-plenue-d2.md): Cowon's own
  firmware, music on the built-in memory and the card, album art,
  connecting it
- [SanDisk Clip Sport Plus](guide/players/sandisk-clip-sport-plus.md),
  [SanDisk Clip Sport](guide/players/sandisk-clip-sport.md) and
  [SanDisk Clip Jam](guide/players/sandisk-clip-jam.md): SanDisk's own
  firmware, music, audiobooks (Sport Plus) and podcasts, connecting them
- [Lotoo PAW 6000](guide/players/lotoo-paw-6000.md),
  [Lotoo PAW GT2](guide/players/lotoo-paw-gt2.md) (also the Gold Touch,
  Gold Touch Titanium and Mjolnir) and
  [Lotoo PAW Pico](guide/players/lotoo-paw-pico.md): Lotoo's own firmware,
  music on the card or the Pico's memory, album art, choosing Storage when
  you connect them
- [Shokz OpenSwim Pro](guide/players/shokz-openswim-pro.md): Shokz's own
  firmware, music, audiobooks and podcasts on its memory, play order,
  connecting it
- [HumanWare Victor Reader Stream 3](guide/players/humanware-victor-reader-stream-3.md):
  HumanWare's own firmware, its SD card in a card reader, the bookshelf
  folders for music, audiobooks and podcasts, playlists, play order
- [Mechen M30](guide/players/mechen-m30.md): Mechen's own firmware, music
  on its card, album art, folder order, why audiobooks wait, connecting it
- [FiiO Android player](guide/players/fiio-android.md),
  [HiBy Android player](guide/players/hiby-android.md),
  [Sony Android Walkman](guide/players/sony-android.md),
  [Shanling Android player](guide/players/shanling-android.md),
  [iBasso Android player](guide/players/ibasso-android.md),
  [Astell & Kern Android player](guide/players/astell-kern-android.md),
  [Cayin Android player](guide/players/cayin-android.md),
  [Innioasis G3](guide/players/innioasis-g3.md) and
  [Other Android player](guide/players/android-other.md): syncing the card
  in a card reader, playlists, updating the library
- [Other Rockbox player](guide/players/rockbox-other.md): any other player
  running Rockbox, its drives, updating its database

---

## 1. Connect your player

QueueSync syncs to a music player that shows up on your Mac as a drive, or
to the player's microSD card in a card reader. How you connect it depends on
the player:

- **Shanling Q2:** see
  [Connect your Q2](guide/players/shanling-q2.md#connect-your-q2-usb-storage).
- **HiBy R1:** see [Connect your R1](guide/players/hiby-r1.md#connect-your-r1).
- **SanDisk Sansa Clip+ or Clip Zip (Rockbox):** see
  [Connect your Clip+](guide/players/sansa-clip-plus.md#connect-your-clip).
- **iPod (5th generation), Rockbox:** see
  [Connect your iPod](guide/players/ipod-video.md#connect-your-ipod).
- **iPod classic or iPod mini (Rockbox):** see
  [Connect your iPod classic](guide/players/ipod-classic.md#connect-your-ipod)
  or [iPod mini](guide/players/ipod-mini.md#connect-your-ipod).
- **HiFi Walker H2 or Surfans F20:** see
  [Connect your player](guide/players/hifiwalker-h2.md#connect-your-player).
- **Innioasis Y1:** see
  [Connect your player](guide/players/innioasis-y1.md#connect-your-player).
- **Innioasis Y2:** see
  [Connect your player](guide/players/innioasis-y2.md#connect-your-player).
- **Snowsky Echo Mini:** see
  [Connect your player](guide/players/snowsky-echo-mini.md#connect-your-player).
- **Snowsky Echo:** see
  [Connect your player](guide/players/snowsky-echo.md#connect-your-player).
- **Snowsky Disc:** see
  [Connect your player](guide/players/snowsky-disc.md#connect-your-player).
- **Snowsky Echo Nano:** see
  [Connect your player](guide/players/snowsky-echo-nano.md#connect-your-player).
- **Shanling M0 Pro or M1 Plus:** see
  [Connect your player](guide/players/shanling-m0-pro.md#connect-your-player)
  ([M1 Plus](guide/players/shanling-m1-plus.md#connect-your-player)).
- **HiBy R3 II (2025) or R3 Pro II:** see
  [Connect your player](guide/players/hiby-r3ii-2025.md#connect-your-player)
  ([R3 Pro II](guide/players/hiby-r3proii.md#connect-your-player)).
- **TempoTec Variations V1 or V3 Blaze:** see
  [Connect your player](guide/players/tempotec-variations-v1.md#connect-your-player)
  ([V3 Blaze](guide/players/tempotec-v3-blaze.md#connect-your-player)).
- **Hidizs AP80 Pro-X or AP80 Pro Max:** see
  [Connect your player](guide/players/hidizs-ap80-pro-x.md#connect-your-player)
  ([AP80 Pro Max](guide/players/hidizs-ap80-pro-max.md#connect-your-player)).
- **Surfans F28:** see
  [Connect your player](guide/players/surfans-f28.md#connect-your-player).
- **AiMoonsa B27, AGPTEK M3 or Ruizu X02:** see
  [Connect your player](guide/players/aimoonsa-b27.md#connect-your-player)
  ([M3](guide/players/agptek-m3.md#connect-your-player),
  [X02](guide/players/ruizu-x02.md#connect-your-player)).
- **Fosi Audio DAP Neo:** see
  [Connect your player](guide/players/fosi-dap-neo.md#connect-your-player).
- **Sony Walkman (before Android):** see
  [Connect your player](guide/players/sony-walkman.md#connect-your-player).
- **Sony Walkman E390 series:** see
  [Connect your player](guide/players/sony-walkman-e390.md#connect-your-player).
- **Cowon Plenue D2:** see
  [Connect your player](guide/players/cowon-plenue-d2.md#connect-your-player).
- **SanDisk Clip Sport Plus, Clip Sport or Clip Jam:** see
  [Connect your player](guide/players/sandisk-clip-sport-plus.md#connect-your-player)
  ([Clip Sport](guide/players/sandisk-clip-sport.md#connect-your-player),
  [Clip Jam](guide/players/sandisk-clip-jam.md#connect-your-player)).
- **Lotoo PAW 6000, PAW GT2 or PAW Pico:** see
  [Connect your player](guide/players/lotoo-paw-6000.md#connect-your-player)
  ([PAW GT2](guide/players/lotoo-paw-gt2.md#connect-your-player),
  [PAW Pico](guide/players/lotoo-paw-pico.md#connect-your-player)).
- **Shokz OpenSwim Pro:** see
  [Connect your player](guide/players/shokz-openswim-pro.md#connect-your-player).
- **HumanWare Victor Reader Stream 3:** take out its SD card and use a card
  reader. See
  [Connect your player](guide/players/humanware-victor-reader-stream-3.md#connect-your-player).
- **Mechen M30:** see
  [Connect your player](guide/players/mechen-m30.md#connect-your-player).
- **An Android player:** take out its card and use a card reader. See
  [FiiO](guide/players/fiio-android.md#connect-your-player),
  [HiBy](guide/players/hiby-android.md#connect-your-player),
  [Sony](guide/players/sony-android.md#connect-your-player),
  [Shanling](guide/players/shanling-android.md#connect-your-player),
  [iBasso](guide/players/ibasso-android.md#connect-your-player),
  [Astell & Kern](guide/players/astell-kern-android.md#connect-your-player),
  [Cayin](guide/players/cayin-android.md#connect-your-player),
  [Innioasis G3](guide/players/innioasis-g3.md#connect-your-player) or
  [any other maker](guide/players/android-other.md#connect-your-player).
- **Another player running Rockbox:** see
  [Connect your player](guide/players/rockbox-other.md#connect-your-player).
- **Another player:** turn on its USB storage (or "mass storage") mode if it
  has one, then connect it with its cable. See
  [A player QueueSync doesn't know](#a-player-queuesync-doesnt-know).

> **Tip:** Only insert or remove a microSD card while the player is turned
> off (not just asleep), or the card can be damaged.

The card must be in a format the player reads, usually **exFAT** or
**FAT32**. QueueSync never erases or formats a card itself, and never
gives erase steps: see [Card format](#card-format).

### Card format

When a card is in a format the player can't read, it can't be set up for
that player. When it's on another partition scheme than the player
expects, has another partition, or leaves part of the card unused,
QueueSync says so in the setup window and on the player's General tab.
Each says what's wrong and what it means, with a **How to Fix This** link to
the "Card format" section of the player's own page, which gives the
maker's way to format the card first and says what formatting removes on
that player.

A partition scheme that hasn't been checked on a real player yet shows as
a grey note, not an orange warning: if the player plays the card, there's
nothing to fix.

Some players, such as the Q2 and the HiBy R1, can't read a card that was
erased in Disk Utility while connected through the player's cable, though
your Mac still opens it there. When QueueSync recognizes such a player over
USB, it says **This card was erased through the Q2's cable**, in the same
places and with the same **How to Fix This** link.

A card formatted on a Windows PC is often **NTFS**. A Mac can read NTFS
but can't write to it, so QueueSync can't sync to such a card. It still
offers the card when you insert it, and the setup window says it's NTFS,
with the same **How to Fix This** link: the card has to be formatted the
way the player reads it first.

A card in the right format can also be **read-only**. The setup window and
the player's General tab say so, and QueueSync won't sync to it. Usually
the small lock switch on the side of an SD card, or of a microSD card's
SD adapter, is down: slide it up, away from the contacts, and insert the
card again. If it isn't locked, macOS may have found a problem with the
card: check it with **First Aid** in Disk Utility.

For a player QueueSync doesn't know, use the player's own format option if
it has one (see its manual). Otherwise, use Disk Utility. Put the card in a
card reader first: some players can't read a card that was erased through
their cable. In Disk Utility, choose **View › Show All Devices**, select the
card itself, click **Erase**, and pick the format the player reads, with
Scheme **Master Boot Record**. **Formatting erases everything on the card**,
including anything the player keeps there (some players keep their firmware
or settings on the card): copy what you want to keep first.

---

## 2. First launch

1. Open **QueueSync**.
2. A short welcome opens. Its three pages say what QueueSync is, how it works
   and, under **Before You Start**, that it never changes your Music, Books,
   Podcasts and Photos libraries, with a reminder to keep a backup of your
   Mac (for example with Time Machine). Click **Continue** to go through
   them, then **I Understand**. It opens by itself only once; to read it
   again, choose **Help › Welcome to QueueSync**. Later, small tips each
   appear once, pointing at something useful: two on your player's page
   (**Choose what to sync** at its tabs, then **Apply and Sync** at its
   **Sync** button, straight after), and two in the browsers, on other days.
   To see them again, click **Show Tips Again** in **Settings › General**,
   then quit and reopen QueueSync; your players and settings stay as they are.
3. Nothing is turned on for a new player, and macOS asks about none of your
   libraries yet. The first time you open a player's **Music**, **Audiobooks**,
   **Podcasts** or **Photos** tab, click its **Allow Access** button. QueueSync
   needs this to *read* that library.
4. Until a player is connected, the sidebar's **Players** section shows the
   **Connect Your Player** page. Once a card is set up it's named after your
   player (**Connect Your Q2**), or still **Connect Your Player** if you've set up
   more than one kind of player; with two it names both, with more it says
   how many. Click the button next to **Your player** and choose yours to see how to
   connect it, and what happens next (the list is explained in step 5,
   under **Choosing your player**). The player you connected last is
   already chosen. The sidebar's
   browsers appear once a player has been read: see
   [The browsers follow one player](#the-browsers-follow-one-player).
5. When your Q2's card is connected, a window asks which player it belongs
   to, then **"Is this your Shanling Q2?"**
   If you're in another app (or QueueSync's window is closed; it keeps running
   in the menu bar), a notification says **Set Up Your Player?** and the window
   waits behind your other windows: click the notification to bring it
   forward. See [When QueueSync needs you](#when-queuesync-needs-you).
   - Click the button next to **Player** and choose **Shanling Q2**. It's
     already chosen when the Q2 is connected by USB cable, or when you chose
     it on the welcome page and haven't set one up yet. If QueueSync doesn't
     recognize the drive and you've already set up a Q2, the window asks
     **Which Player Is This?** and nothing is chosen. Another player? Click
     **Set Up a Custom Player…** at the bottom left of the list: see
     [A player QueueSync doesn't know](#a-player-queuesync-doesnt-know).

     **Choosing your player.** The button
     shows the player chosen, or **Choose a Player**; clicking it opens a list in up to three parts, each under a large heading. When the drive is a player
     on a USB cable, the player it looks like comes first, under **Recognized
     Now**, or every one it could be when players built on the same chip look
     the same to your Mac. Then the players you've set up,
     under **Your Players**, then, under **Add a New Player**, every other
     player, with a grey bar over each maker (Apple (Rockbox), HiBy,
     Shanling, Snowsky…), then players you set up yourself, and **Other**
     (such as **Other Rockbox player**) last. Type in the search field to
     narrow it: the maker, the model or part of it ("R3", "Echo Mini"),
     without worrying about spaces or punctuation. Select a player and click
     **Choose**, or double-click it; Return chooses the selected one.
   - Type a **Name** if you like, such as "Sam's iPod". It starts as the
     card's name, and a line says so if another player already has that name.
     See [Naming your players](#naming-your-players).
   - Check which firmware it runs: **Shanling (stock)** or **Q2 Pod**.
     The maker's own firmware is selected to start with, since that's what
     most players run, so **Continue…** works straight away; change it if
     you installed another. (A player connected by USB that runs
     **Rockbox**, such as an iPod or a Sansa Clip, starts on **Rockbox**:
     Rockbox's own USB name says so. A player with only Rockbox listed
     starts on it too. Change it if your firmware is a modified one.) If
     you're not sure: Q2 Pod looks like an iPod; stock is Shanling's own
     look. Running something else? Choose **Other or
     modified firmware…**: see
     [Firmware QueueSync doesn't list](#firmware-queuesync-doesnt-list).
   - The firmware you choose here only tells QueueSync
     what your player runs. Saving the maker's firmware, so you can go back
     to it, is offered when you install other firmware with **Install
     Firmware…**: see Keeping a way back to stock on the
     [Q2](guide/players/shanling-q2.md#keeping-a-way-back-to-stock) and
     [R1](guide/players/hiby-r1.md#keeping-a-way-back-to-stock) pages.
   - Coming from **Q2 Sync**, QueueSync's predecessor? The card has to be
     erased first: see [Coming from Q2 Sync](#coming-from-q2-sync). Then click
     **Import My Selections from Q2 Sync…** here, and **Allow Access** in the
     window that opens (Q2 Sync's folder is already selected; QueueSync only
     reads it). The music, audiobooks, podcasts and photos you had selected are
     selected here too; other settings aren't brought over. If you used several
     cards with Q2 Sync, it asks whose selections to import. If audiobooks,
     podcasts or photos were switched on, **Q2 Pod** is selected as the
     firmware, since stock firmware only syncs music. The button shows only for
     a Q2, and only if Q2 Sync's settings are on this Mac, even after you
     deleted the app.
   - This window pops up by itself only for a Q2 connected by USB cable. A
     card in a card reader (or any other drive) is listed in the sidebar under
     **Players** instead: click **Set Up…** next to it. Once set up, your card
     is recognized either way. A new player plugged in while another player
     is connected waits there too, and asks by itself once the other is
     unplugged.
   - Click **Continue…**. macOS shows the card in a window: make sure the card
     itself is selected, then click **Allow Access**. This lets QueueSync change
     files on this card only. (For an iPod or built-in memory, the window
     says that instead of "card".) QueueSync only ever writes to a drive you
     confirm here. It remembers the drive by its unique ID, so other drives
     are never mistaken for it.
   - Clicked **Ignore This Drive** on a drive that is not your Q2's card?
     QueueSync won't ask about it again. Did it by mistake? Open
     **QueueSync › Settings** and click **Ask Again About Ignored Drives**.
   - Only drives a player can read are offered: for the Q2, exFAT or FAT32.
     A Mac-formatted drive (APFS or Mac OS Extended) isn't listed.

From now on, QueueSync recognizes your card automatically and shows it under
**Players** in the sidebar, like Finder does. When you plug it in, or open
QueueSync's window with it already connected, its page opens on the
**General** tab; with no Q2 connected, the window opens on **Artists**. The
first time nothing is chosen for it yet, a small tip, **Choose what to sync**,
points at the tabs; click **×**, or anywhere else, to close it. If you
go to one of the sidebar's browsers and come back, the page is on the tab you
left it on. **View › Show Q2 General**, **Show Q2 Music**, **Show Q2
Audiobooks**, **Show Q2 Podcasts** and **Show Q2 Photos** go straight to a tab while the Q2 is
connected; with no player connected, **View › Show Player** opens **Connect Your Player**. It works with one card at a
time: if more than one card you've set up is connected (say your Q2 by USB
and a spare card in a reader), one is shown (the one you just set up or last clicked), and the
others are listed below it in grey. Click one to switch to it (not while a
sync or Verify Card is running). Switching only shows it: its **When this
player connects** setting runs when you plug it in, not when you click it.

### Naming your players

QueueSync shows a player under its card's name in Finder until you give it a
name of its own, which helps when two cards have the same name. Type it under
**Name** in the setup window, or later:

- at the top of the player's **General** tab, or
- in **QueueSync › Settings › Players**: select the player under **Your
  Players** and click **Rename…**. This works while it's unplugged, too.

Any characters are fine. The name is only used in QueueSync, on this Mac: the
card keeps its own name, which Finder and the **Allow Access** window show.
Empty the field to go back to the card's name. Forgetting the player forgets
its name, and a card you erase is set up, and named, as a new player.

If you rename the card in Finder instead, the new name appears the next time it
connects, or straight away if it's connected now, unless you've given the
player a name in QueueSync. Your settings stay as they were. Don't rename the
card while a sync or Verify Card is running.

### A player with built-in memory and a card

Some players (such as the Sansa Clip+ and Clip Zip on Rockbox) have
built-in memory as well as a microSD card, and your Mac shows each as its
own disk. The player lists music from both in one library, so QueueSync can
sync to both. Each drive keeps its own choices: what to sync, playlists and
settings. The Innioasis Y2 is one of these too. The Snowsky Echo Mini and
Snowsky Echo have built-in memory as well, but QueueSync syncs only their
card for now.

- **Setting up.** When both drives come in together, one window sets up
  both: you choose the player and firmware once, then there's a row for
  each drive with its role and size (**Built-in, 8 GB**, **Card, 128 GB**).
  Both are checked; uncheck one to leave it for later. macOS then asks for
  access twice, once for each drive: click **Allow Access** each time.
- **Which drive is this?** QueueSync usually knows which drive is the
  built-in memory and which is the card, and says so in a line. If it
  can't tell, the window asks **Which drive is this?**, once. A card in a
  card reader is always the card.
- **A drive that turns up later** (a card put in after setup, or the
  built-in memory when you first set up the card in a card reader) gets the
  window with the player and firmware already filled in, asking only which
  drive it is.
- **One name for the player:** its model's short name (**Clip+**), or the one
  you give it. Its drives keep their own names in Finder.
- **In the sidebar** the player has one row, with its drives under it
  (**Clip+ › Built-in**, **Card**). Click a drive to see its page. A drive
  that isn't connected, or not set up, is greyed out. Firmware, auto-sync
  and album covers are the player's: changing them on one drive changes
  them on both.
- **Syncing** goes through every connected drive in turn: each shows its
  own preview (**Next Drive** moves on when one is up to date), with one
  log and one result covering both. **Eject** ejects all of the player's
  connected drives.
- **Only the card connected** (in a card reader, say) is fine: it syncs on
  its own, and its playlists still work once it's back in the player.
- **Chosen for both drives?** The preview warns when something you chose
  for this drive is also chosen for the other one (**Also on Built-in: 3
  albums.**), because the player would list it twice. It's only a warning.

### Firmware QueueSync doesn't list

Many players can run community firmware instead of the maker's, and new
versions keep appearing. QueueSync lists only the firmwares that change
what it writes to the card and that many people use. One that only changes
the look, the sound or the extras syncs like the stock firmware: choose
stock.

For any other firmware, choose **Other or modified firmware…**, the last
choice under the firmware in the setup window. It shows for every player
QueueSync knows, even one with a single firmware. It opens the pages under
[A player QueueSync doesn't know](#a-player-queuesync-doesnt-know), already
filled in. The first page, **Your Player**, shows:

- **Start from:** the player, with **Based on** asking what your firmware is
  built on. Most modified firmware keeps the folders and playlists of the
  firmware it comes from, so every answer that follows is already close:
  - **The player's own firmwares** (its stock firmware first, chosen at
    first): pick the one yours is a version of, such as **Sonix** for a
    firmware built on Sonix.
  - **Rockbox** (unless the player already lists it): for a firmware built
    on Rockbox. It takes Rockbox's folders and playlists, on your player's
    own card and storage.
  - **Not sure (music only):** only music, in the stock firmware's music
    folder. Nothing else on the card is touched; choose more on the next
    pages once you know what your firmware does.

  Change only what your firmware does differently: extra folders for
  audiobooks or podcasts, say, or another playlist format.
- **Name:** "Shanling Q2 (Other firmware)", selected so you can type your
  firmware's name over it, for example "Shanling Q2 (Rockbox)". The short
  name and icon stay the player's, so QueueSync still says "your Q2".

Click **Save** and the setup window chooses your new player; carry on with
**Continue…**. Click **Cancel** and the firmware you had chosen before comes
back. QueueSync can't tell which firmware a player runs (over USB a modified
firmware looks like stock), so it asks once, here.

A card you've already set up keeps its player. To use your own player
instead, click **Forget This Q2…** (with your player's short name) on the
card's **General** tab and set the card up again; the first sync's preview
shows what will change.

### A player QueueSync doesn't know

QueueSync can sync to a player it doesn't know yet, as long as the player
shows up on your Mac as a drive (or its card goes in a card reader) and
plays music from folders. Describe it once in a few short pages. Each
page's name is the heading at the top, with the step number under it, and
its choices are in gray boxes with a note under each, like a player's
**General** tab:

1. In the setup window, click the button next to **Player**, then **Set Up
   a Custom Player…** at the bottom left of the list (it also shows in the
   middle when a search finds nothing). You can also choose **Player › New Custom Player…**, or open
   **QueueSync › Settings › Players** and click **New…** under **Custom Players**.
2. **Your Player:** first **Start from**, then the player's name ("My Sony
   Walkman"), a short name used in sentences ("Walkman"), and an icon.
   Picking a player under **Start from** never changes the name or icon
   you've typed. When you edit a player later, this page is just the name
   and icon, titled **Name and Icon**.

   **Start from:** keep **From Scratch** to answer each step yourself, or
   click it to pick a player to copy from (any player QueueSync knows, or
   one you set up before; the list works as in **Choosing your player** in
   [First launch](#2-first-launch), except that players you've set up are
   listed under their maker rather than first). To go back to answering
   each step yourself, click **Start from Scratch** at the bottom left of
   the list. For a player QueueSync knows, also choose which of its
   firmwares to copy, such as **Q2 Pod** for the Shanling Q2. A copy
   fills in the answers that follow, so you only change what's different.
   It never copies how QueueSync recognizes that player over USB, or
   anything only that player can do (installing firmware, the Cover Flow step,
   data backups). The line under the button says what your choice fills
   in; hover over the button for what a copy never does.
3. **Features:** under **Syncs**, Music is always on; turn on
   **Playlists**, **Audiobooks**, **Podcasts** and **Photos** if your player
   shows them. This decides the tabs on the player's page. Under
   **Covers**, turn on **Add covers** and choose what the player reads them
   from: **A picture file beside the songs** (most players), **Art embedded
   in each song** (the "embedded art" players' manuals mention) or
   **Both**.
4. **Audio Formats:** choose what the player plays: **MP3**, **AAC**,
   **Apple Lossless (ALAC)**, **WAV** and **AIFF** (the only formats Apple
   Music, Apple Books and Podcasts give). All five start checked; at least
   one is needed. Songs, audiobooks and podcast episodes in a format left
   unchecked aren't copied: they're listed as "Can't play on Walkman: ALAC"
   (with your player's short name). Many low-cost players don't play Apple
   Lossless. Check every format the player plays, even ones your library
   doesn't have: with conversion on, songs the player can't play are
   converted to a format checked here.
5. **Folders:** a folder at the top of the card for each feature. The
   defaults, `Music`, `Audiobooks` and `Podcasts`, match the folders Android
   players use. Turn on **My player also has built-in storage** if your player
   has built-in memory as well as a card slot and shows up on your Mac as
   two disks: QueueSync then syncs each as its own drive. While a card uses
   the player, this can be turned on but not off. With Playlists checked,
   **Put playlists** says where they go: **In their own folder** (named
   here), **At the top of the card**, beside the folders, for players such
   as FiiO and Cayin that read playlists only there, or **In the music
   folder**, with the songs, for players such as Sony's Android Walkmans
   that read them only there (song paths then start from that folder:
   `Artist/Album/01 Song.mp3`). While a card uses the player, this can't change.
6. **Playlists** (if checked):
   - **Playlist Files:** the file type (`.m3u8` or `.m3u`), and whether the
     player finds playlists itself or you import them.
   - **Reminder After Each Sync** (with **I import them**): what you do on your
     player to load new playlists, such as "Open Playlists and choose
     Import." QueueSync adds it to the steps it shows after each sync. It's
     optional: the box shows what the step says when it's left empty ("If
     your playlists don't appear, import them on your Walkman", with your
     player's short name).
   - **Rarely Needed:** the line endings, and **Byte-order mark (BOM)** at
     the start of each file, which some players, such as HiBy's, need to
     read accented names.

   Most players read `.m3u8`; choose `.m3u` if your player's manual names it.
7. **Song Paths** (if Playlists is checked): where song paths start, in
   **Paths start from**: **The playlist's folder** (`../Music/…`), **The top
   of the card** (`/Music/…`), **The player's name for the card** (such as
   `/sdcard/Music/…`) or **A drive letter** (`A:\Music\…`). With **The
   player's name for the card**, type what **The player calls the card**
   (such as `/sdcard`) and, if your player has built-in storage, what **The
   player calls its built-in memory** (such as `/internal`); with a drive
   letter, the **Drive letter**. **Use backslashes** writes `\` between
   folders, as Windows does (always on with a drive letter). The
   **Example** box shows how a song is written in a playlist and follows
   every choice; with built-in storage and **The player's name for the card**
   it shows a song on the card and one in built-in memory. Most players read
   paths from the playlist's folder; your player's manual or forum usually
   shows a playlist line to copy.
8. **Screen** (if Photos is checked): the screen's width and height in
   pixels, from the player's spec sheet. Photos are copied at twice that.
9. **Review:** every answer in two boxes: **Player** (the name with the
   short name in brackets, built-in storage, the audio formats and the
   screen size) and **Syncs** (each feature's folder and where covers go). If something still needs fixing, it's listed in
   an orange **Before Saving** box above the buttons and **Save** waits. If
   saving fails, the reason is in a red box there.

Each page checks its own answers as you go: if something needs fixing (two
features in the same folder, a playlists folder with no name, or an empty **The player calls its built-in
memory**, say), it's listed in an orange **Before Continuing** box just
above the buttons, and **Continue** waits until it's fixed.

The pages are all the same size, so **Cancel**, **Back** and **Continue**
stay in one place from page to page. A page taller than the window, such
as one with the orange box showing, scrolls between the page's name and
the buttons.

After a sync, QueueSync reminds you to update the player's library. A
player copied from another keeps that player's steps for it; one started
from scratch gets a general line.

Click **Save**: the setup window selects your new player, and you carry on
as for any player.

A player you set up looks for music that isn't from your Mac only inside
its own folders, so a phone's ringtones and recordings are never offered
for deletion. Hidden items and folders QueueSync didn't create are never
touched, as for every player.

**Change or delete a player:** choose **Player › Edit Players…** (or open
**QueueSync › Settings › Players**) and look under **Custom Players**. Select a player, then
click **Edit…** (or double-click it) to open the same pages. While a card uses the player,
its folder names and playlist file type can't change, because QueueSync
can't move what's already on the card, and **Review** lists what changes at
that card's next sync before you save. Unchecking an audio format removes
those songs, audiobooks and episodes from the card at the next sync, like
anything else you stop syncing. **Delete** waits until no card uses
the player: forget that card first, under **Your Players** in Settings or with
**Forget This Walkman…** (with your player's short name) on its **General**
tab. Deleting a player changes nothing on any card.

**Save your players to a file, or send one in:** under **Custom Players**,
**Export…** saves the selected players to a file (select several with ⌘ or
Shift, or none for all of them): a backup, or a way to bring them to
another Mac. If you got a player working that QueueSync doesn't know, you
can send that file in so it becomes one of QueueSync's own players for
everyone: write in **Notes** which firmware the player runs and what you
tried (music, playlists, covers, audiobooks) and what worked, export, then
follow **How to send in a player**. **Import…** opens such a file and lists
each player in it before anything is saved: **Will be added**, **Already in
your players**, or why it **Can't be imported** (a player QueueSync would
refuse to sync with, or one of QueueSync's own). For a player you already
have, set up differently, choose **Keep Both** (the file's copy is added
with a number after its name) or **Replace**. Replace isn't offered when a
card uses that player and the file changes its folders or playlist file
type, for the same reason those can't be edited.

### New players without a new QueueSync

QueueSync keeps its list of players up to date by itself: when
QueueSync starts, then once a day, it fetches the latest list from GitHub
(at QueueSync's own address there, queuesync.emediadesigns.com), so new
players and corrections arrive without a new version of the app. It only uses a list signed by QueueSync's
developer, and nothing about you is sent. **QueueSync › Settings › General**
shows which list is in use ("List updated …") and has **Get support for new
players automatically** to turn it off. When a new list adds players, a
notification names them. When it adds audiobooks, podcasts or photos to a player
you've set up, a notification says which tab to turn them on in; nothing turns on
by itself. Both show only if notifications are on for QueueSync. A player taken
off the list stays working for cards already set up with it.

Know a player QueueSync doesn't, or spotted something wrong? Choose **Help ›
Send a Player Report…**. A player you set up yourself can be sent as a file:
see "Save your players to a file, or send one in" above. The list is public
at [github.com/PaleoLabs/queuesync-players](https://github.com/PaleoLabs/queuesync-players).

### Forgetting a player you no longer have

The player menu lists **Your Players** first: every player with a card
QueueSync remembers. To take a player you sold, lost or retired off that
list, open **QueueSync › Settings › Players** and look under **Your Players**. Every
player QueueSync remembers is there by [its name](#naming-your-players), with its model
under it and **Connected**, when it last synced (**Last synced Dec 26**) or
**Never synced**; a player with built-in memory and a card shows as one row. A
card you erased and set up again leaves its old entry behind: it's the one
that isn't **Connected** while the card is. The list shows four players; with more, it shows a scroll bar, as **Custom Players** does. Select it, click **Forget…** under
the list, and confirm. A connected player is ejected first (every drive
of it), then forgotten; if it can't be ejected, or QueueSync is still using
it, nothing is forgotten and the line under the list says why.
QueueSync forgets the card's settings and what it knew was on it; nothing
on the card is changed, and if the card connects again QueueSync asks to
set it up. A connected player can also be forgotten from its own page,
with **Forget This Q2…** (your player's short name) on its **General** tab,
which leaves it connected.
That forgets the whole player too: on a player with built-in memory and a
card, both drives.
If it was the last card of the player picked on the welcome page, that
choice is cleared too, so a new card isn't offered as that player.

Moving a card to a different player? The old player's playlists and covers
stay on it unless you delete them yourself in Finder.

### New versions of QueueSync

QueueSync asks GitHub whether there's a newer version when it starts, then once
a day. If there is, a small window says so: **View on GitHub** opens the
download page, **Later** closes the window until the next check, and **Skip
This Version** stops it coming back until there's a newer one. The menu bar
item offers the new version too. To look yourself, choose **QueueSync › Check
for Updates…**. To turn the automatic check off, uncheck **Check for new
versions automatically** in **QueueSync › Settings › General**. Nothing about
you is sent, not even the version you have.

QueueSync never updates itself. Download the new version, quit QueueSync and
replace the copy in your Applications folder with the new one. Your settings
and Q2s are kept.

**Help › Release Notes** opens the list of versions on GitHub, with what
changed in each.

---

## 3. Choose what to sync

1. Click your Q2 in the sidebar, then the **Music** tab.
2. The first time, click **Allow Access to Music…**, then **Allow** when macOS
   asks. QueueSync only reads your Music library, and macOS remembers the answer.
   If you clicked **Don't Allow**, the tab says **QueueSync Can't Read Your
   Music**: click **Open System Settings…**, turn on QueueSync under **Media &
   Apple Music**, then click **Check Again**.

   Once it's allowed, QueueSync reads your Music library when you open this
   tab. While **Sync music** is on for the player, it also does when the window
   opens and whenever the Q2 connects. To re-read it (after adding music, say), click **Refresh
   Music** at the top right, or choose **File › Refresh Music** (**⌘R**). In the sidebar's Books, Episodes and Photo Albums
   browsers, and on the player's **Audiobooks**, **Podcasts** and **Photos**
   tabs, the same button and **⌘R** refresh that library instead
   (**Refresh Audiobooks**, **Refresh Podcasts**, **Refresh Photos**). While a
   library is being read, the button is dimmed and the box at the bottom of the
   sidebar says so.
   Where there's nothing to refresh, such as the player's **General** tab
   with Music off or a tab that only says which firmware you need, the button
   isn't shown and **File › Refresh** is dimmed.
   **Switching Music libraries?** Quit QueueSync first, then open it again after
   Music has opened the other library. Otherwise QueueSync may keep showing
   the old one.
3. Check **Sync music onto** your Q2. Under **Sync:**, choose one (it starts on
   **Selected**, with nothing chosen yet, and **Sync** waits until you choose):
   - **All music**: everything that can be copied, plus all your
     playlists. The lists below still show, every row checked in grey, so you
     can look through what goes; the list buttons show no counts.
   - **Selected artists, albums, genres, and playlists**: choose what you want
     in the **Artists**, **Albums**, **Genres** and **Playlists** tabs. Use the
     **Search** box to find things quickly (**⌘F** puts the cursor there);
     click the **×** in it to clear the search. Albums show their artist and
     playlists their folder in a column, and every list has a song count.
     A song that's in a playlist more than once counts each time, as in Apple
     Music; the total at the bottom counts it once, since it's copied once.
     Click a column header to sort by it; click again to reverse the order.
     Names sort as on the Q2: a leading "The", "A" or "An" is ignored, so
     "The Example Band" is under E, in every list and browser.
     **Deselect All**, at the bottom right, unchecks everything on the tab
     (artists, albums, genres and playlists); **⌘**-click a box to uncheck
     only the list that's showing. The Audiobooks, Podcasts and Photos tabs
     have the same button. The number on each list's button, such as
     **Artists (3)**, counts what's checked in that list. An album that a
     checked artist brings whole has a grey checkmark, and counts too: hover
     over it to see the artist. An album with other artists on it as well has
     none, as only the checked artist's songs go. Something you
     checked that's no longer in your Music library isn't counted, but stays
     checked in case it comes back. If nothing listed is checked and the card
     holds songs QueueSync put there, an orange note says the next sync
     removes them. The other three tabs show the same note when nothing is
     chosen, also when **Automatically copy**, **Automatically include photos
     from** or **Only favorites** finds nothing to copy. If something is checked
     but none of it can be copied, such as only protected books, the note says
     **Nothing chosen can be synced**. It doesn't show while a checked item
     that can't be copied has a copy on the card, which stays. **Deselect All**
     shows only when something listed is checked, on every tab.

   On a player that gets no playlists from QueueSync, such as the Innioasis Y2,
   the **Playlists** list says so: "The Y2 gets the songs, not the playlist."
   You can still choose by playlist. In the sidebar's **Playlists** browser,
   the icons count the playlist's songs, and their hover tips say the same.

   On some players, a line with an ⓘ under the choices says something about
   that tab's content on that player, such as that its playlists are
   untested and why. It shows only where the evidence is very thin: Sony's
   Walkmans (before Android and Android), FiiO's, Shanling's and iBasso's
   Android players, the Innioasis G3, the Hidizs AP80 Pro Max and the
   TempoTec Variations V1 and V3 Blaze (whose ALAC and AIFF are untested
   too), the Cowon Plenue D2 (AAC and covers), the SanDisk Clip Sport Plus
   (its formats) and the Clip Sport (podcasts). A feature backed by the maker's own documents gets no line, even
   if no one has checked it on a player yet. The
   Audiobooks, Podcasts and Photos tabs, and the General tab's **Covers**,
   show the same kind of line where the player's definition gives one.

   A grey line under the choices says "Only songs in your Music library on
   this Mac are listed", like the line on the Audiobooks, Podcasts and Photos
   tabs. Hover over it: songs that are only in iCloud are listed but aren't
   copied until you download them in Music, and copy-protected songs can't
   be copied. Long explanations throughout QueueSync work the same way: a short
   line on screen, and the detail when you hover over it.

   **Music on another drive, or in another folder?** macOS lets QueueSync read
   only your Mac's own Music folder. If songs you chose are somewhere else, such
   as on an external drive, in Documents or in Downloads, an orange line says so: "312 songs are
   outside your Music folder. QueueSync needs access to copy them." Click
   **Allow Access…**: a window opens at that drive or folder, already selected.
   Click **Allow Access** there. macOS may then ask a question of its own, whether
   QueueSync may use files in that folder or on that drive: click **Allow**. If you
   click **Don't Allow**, the songs aren't copied until you allow it in **System
   Settings › Privacy & Security › Files & Folders** and click **Allow Access…**
   again. QueueSync only reads the folder or drive, and remembers it, even
   after the drive has been disconnected. With songs in several places, the line
   stays until you've allowed each one. Until then those songs are listed under
   **Can't Sync** with the drive's or folder's name, copies already on your Q2
   stay, and the rest syncs, automatic syncs included. You allow each place once
   on each Mac.

   If there's no list to show, because QueueSync may not read your library, the
   read failed, or the library is empty, a message fills the tab instead, the
   checkbox included. While music is on for the player, the message has a
   **Turn Off Music** button below its others. It's the same as unchecking
   **Sync music onto** your Q2: nothing happens until you click **Apply**,
   **Revert** undoes it, and your choices are kept. The other three tabs have the
   same button. With Music on, a sync stops as long as the library is empty or
   can't be read, so turn it off to sync the rest.

**Don't want music on your Q2?** Uncheck **Sync music onto** your Q2 (for
example, to sync only audiobooks). Everything below it dims, and QueueSync no
longer reads your Apple Music library when it syncs, so it works even if Music
can't be read. Your choices are kept for when you turn it back on. If the card
holds songs QueueSync put there, an orange note says so: nothing is removed
until you click **Apply**; then the next sync removes them, as Finder does.
Music you copied onto the card another way is never touched.

The other three work the same way. With audiobooks, podcasts or photos off,
QueueSync doesn't read that library when it syncs, and the next sync removes what
it put on the card, even if it has no access to the library on this Mac.

To check everything in a tab at once, hold **⌘** and click an unchecked box.
**⌘**-click a checked box to uncheck everything. Only that tab changes. With
something in the **Search** box, only the items shown change. This checks only
what's listed now: an artist you add to your library later starts unchecked.

Everything you choose is combined: a song is synced if its artist, album, genre
or any of its playlists is checked. When you check an artist, their new albums
sync automatically next time.

**Converting songs.** The **Conversion** section on your player's
**General** tab works like the Options on Finder's iPod page. Both switches
start off, are saved as soon as you change them (no **Apply**, like
**Covers**), and take effect at the next sync. Your files on the Mac are
never changed: only the copy on the card is converted. While a switch is on,
a **Convert to** menu shows under it.

- **Convert songs the {player} can't play** (shown only for a player that
  doesn't play all five formats): songs in a format it can't play are
  converted instead of left out. Choose AAC or MP3 at 128, 192, 256 or
  320 kbps, or Apple Lossless, FLAC or WAV, whichever the player plays. On a
  player that plays MP3 but not AAC (such as low-cost MP3 players), MP3 at
  256 kbps is chosen until you pick another: the copies stay small, with
  their tags, cover, and gapless playback. On a player that
  plays FLAC but not Apple Lossless (such as the Innioasis Y1 and Y2, the
  Snowsky Echo Mini and Echo, and the Fosi Audio DAP Neo), FLAC is chosen until you pick another: the
  songs stay lossless, with their tags and cover, though a FLAC copy is
  about three to four times the size of AAC at 256 kbps.
- **Convert higher bit rate songs** (shown for a player that plays AAC or
  MP3): lossless songs (Apple Lossless, WAV, AIFF), and songs above the
  chosen bit rate, get a smaller copy at that rate, so more music fits. The
  menu lists AAC, then MP3, at 128, 192, 256 and 320 kbps, whichever the
  player plays. AAC is chosen until you pick another (it sounds better at
  the same bit rate); on a player that plays MP3 but not AAC, MP3. Songs
  at or below the bit rate are copied as they are, whatever their format.

With both checked, a song the player can't play that's also lossless or above
the bit rate gets the smaller AAC (or MP3). Converting takes time (about 2 seconds a
song on an M1, so roughly 35 minutes per 1,000 songs). Under its counts,
**Ready to Sync** says how many songs it converts and to what, for example
"540 songs converted to AAC 192 kbps (about 20 minutes)". Times say "about"
because they're estimates, the time is left out when it's under a minute,
and when songs go to two formats (both switches on) it just says "540
songs converted". In
**Details**, each song in the **Add** and **Update** lists that's converted
shows ⟳ and its format ("Converted to Apple Lossless"), or "Resampled" when
it keeps its format and only its sample rate or bit depth changes.
The progress line says "Converting" and the time is an estimate. An automatic sync asks first
when converting would take more than about 10 minutes. Changing either switch
or its menu re-makes those songs at the next sync, or copies the original
back when you uncheck it. The Music tab's song-count line ("about 1.2 GB")
and the capacity bar count converted songs at their estimated size, so
turning conversion on can make a selection fit; songs already on the card
that get smaller show as **To free**. In the sidebar's Music browser, a song that's converted
shows ⟳ in its **On** column ("Converted to AAC 256 kbps" or "Resampled"). Audiobooks and
podcast episodes are never converted.

**Sample rate and bit depth.** Some players play a format only up to a
sample rate or bit depth: a low-cost player may play 16-bit, 48 kHz FLAC
but not a 24-bit, 96 kHz album. When QueueSync knows a player's limits
(from its maker's manual), a song over them counts as one the player can't
play, even in a format it plays: it's listed as, for example, "Can't play
on {player}: FLAC at 24-bit, 96 kHz". Turn on **Convert songs the {player}
can't play** to convert it instead: a lossless song stays in its own format
when QueueSync can write it (24-bit, 96 kHz FLAC becomes 16-bit, 48 kHz
FLAC), and other songs become the format you chose. Every converted song on
that player is made within its limits. Most players have no limits, so
nothing changes for them. Apple Lossless, FLAC and WAV copies of a 24-bit
song are 24-bit too, unless the player's limit is lower.

The line at the bottom of the Music tab shows:

- how many songs your selection holds, how long they play for in total
  (for example "2h 35m" or "3d 4h"), and how much space they use (hover over
  the size for what it means, on every tab);
- **"can't be synced"**: click it to see songs that won't be copied: songs
  only in iCloud (QueueSync never downloads them; if they're your own music,
  download them in Music first) and protected (DRM) songs, which includes
  every song from an Apple Music subscription; songs whose file is missing or
  empty, and songs too big for a FAT32 card while it's connected (see
  [the FAQ](#10-frequently-asked-questions)); on a player you set up,
  also songs in an audio format it doesn't play ("Can't play on Walkman:
  ALAC"), whose copies already on the card are removed at the next sync;
At the bottom of your Q2's page, on every tab:

- the **capacity bar**: your music, audiobooks, podcast episodes and photos,
  what you've unchecked, what this sync will add, what it will free (**To
  free**: photos an earlier version copied at full size, which it redoes at
  screen size), **Other** (everything else:
  the player's own data such as its library and settings, playlists and
  album covers, and music copied there another way), free space, and
  **Reserved**, striped, at the bar's right end: the space QueueSync always
  leaves free for the player's own use (200 MB on most players). Hover
  over any legend item to see what it means. A sync removes what you've
  unchecked before it copies anything, so that space counts as free: when
  the new songs need it, **Not selected** shrinks by what they take. If
  your selection still won't fit, **To add** shows only what fits, and the
  rest is red **Over**: red stripes on **Reserved** for what reaches into
  it, and a solid red part past the bar's end only for what's more than
  the card holds. Over's size in the legend counts both, as does the
  warning under the bar. If Other is large, its tooltip adds that songs copied
  onto the card another way that match your library are kept at the next
  sync rather than copied again, so less may be added (the sync preview
  checks exactly). If you add or delete files on the card in Finder, the bar
  shows it when you come back to QueueSync. Synced files you deleted there no
  longer count as on the card; those you still sync count under **To add**, and
  their **On Player** marks go. During a sync, the bar keeps its numbers from
  before and shows the new ones when the sync ends; the free space under the
  player's name goes down as files are copied. If QueueSync can't read the card, the bar shows only used
  and free space, with a note to grant access again on the General tab.
  Right after you connect, while QueueSync reads its record of what it put
  on the card, the bar also shows only used and free space, with
  **Calculating…**; if that record can't be read, a note says so.
  **Allow Access…** only renews the permission: your selections and the
  card's other settings stay as they are.

Like Finder's iPod page, nothing you choose is saved straight away. As soon as
you change anything, the **Sync** button becomes **Revert** and **Apply**:

- **Apply** saves your choices for this Q2 and starts a sync (with
  **Review & Sync**, below, the preview opens first).
- **Revert** puts back the choices you had, and **Sync** returns.

**Sync** and **Apply** have a menu, the arrow on their right, with two
choices. Choosing one goes ahead straight away, with **Apply** after saving
your changes. It's also kept, for every player: the checkmark shows what a
click on the button does.

- **Review & Sync** (to start with): the preview opens first, and the button
  reads **Sync…** or **Apply…**.
- **Sync Now**: the sync starts straight away, and the button reads **Sync**
  or **Apply**. It still stops at the preview for anything that needs you: a
  library that looks wrong or suddenly has no playlists, a different Music
  library, not enough space,
  converting that would take more than about 10 minutes, audiobooks, podcasts or photos switched on that QueueSync has no
  access to, or the first sync of a card that was already synced,
  from another Mac or before you clicked **Forget This Q2…**. Files QueueSync didn't put there are left. **Sync Complete** says so,
  with anything else the preview would have pointed out: songs or
  audiobooks that can't be synced, albums over the Q2's photo limits, and
  anything also chosen for the player's other drive.

The **Player** menu's sync item (⇧⌘S), the sidebar's right-click menu, the Dock menu
and the menu bar item follow the same choice: they read **Review & Sync…**
or **Sync Now**. They're grayed out while the Q2's page has changes you
haven't applied: click **Apply** or **Revert** there first.

Your changes stay while you switch between the Music, Audiobooks, Podcasts and General tabs. They
are thrown away, without asking, if you go to another page in the sidebar,
switch to another Q2, unplug the Q2 or quit QueueSync.

While a sync is under way the button reads **Stop**. Stopping keeps the
choices you applied.

### Audiobooks (Q2 Pod)

QueueSync copies audiobooks from **Apple Books**, the way Finder syncs them to
an iPod. They go in the card's `Audiobooks` folder, one folder per book, where
Q2 Pod lists them under **Library › Audiobooks**: they remember your place,
have chapters, and stay out of your music and shuffle.

1. Click your Q2 in the sidebar, then the **Audiobooks** tab.
2. The first time, click **Allow Access to Apple Books…**. A window opens at Apple
   Books' folder, already selected: click **Allow Access**. QueueSync only reads
   it, and remembers the permission.
3. Check **Sync audiobooks onto** your Q2, then under **Sync:** choose **All
   audiobooks** or **Selected audiobooks**. Under Selected, choose
   **Authors** or **Books** in the bar above the list, like Artists and
   Albums on the Music tab, and choose what you want. Choosing an author
   syncs every book by them, including books you add to Apple Books
   later; **Unknown Author**, at the end, covers books with no author. A
   book chosen by its author shows a grey checkmark in the Books list, like an
   episode the Podcasts tab's rule copies: hover over it to see which
   author brings it. The bar shows how many are checked in each, e.g.
   **Authors (2)**; Books counts the grey checkmarks too, so it matches the
   footer. **Deselect All**, at the bottom right, unchecks every author and
   book. The search box searches the list
   that's showing: authors by name, books by title or author (**⌘F** puts
   the cursor there). **⌘**-click a box to check or uncheck everything shown.
   Both lists have column headers: click one to sort by it. The Authors
   list sorts by **Author** or **Books** (how many), with **Unknown
   Author** always last. The Books list has **Title**, **Author**,
   **Length** and **Size**; a book with no author says **Unknown Author**
   in grey and sorts last by Author, as in the Authors list. Its last
   column, **Note**, always shows, even when no book needs one: it says
   why a book can't be synced (**Protected (DRM)**, **Not downloaded**,
   **Empty file**, **Too big for this card**…)
   or warns that a file may be too long.
4. Click **Apply**, as for music.

- **Protected books can't be synced.** Most audiobooks bought in the Apple
  Books store are protected (DRM) and play only in Apple's apps. They're
  listed with a lock and **Protected (DRM)**, and their boxes can't be
  checked. Books you added
  yourself, such as DRM-free `.m4b` files, sync.
- **Only downloaded books are listed.** A book that's only in iCloud doesn't
  appear: download it in Apple Books first.
- **Very long books:** Q2 Pod can't play a single file of 2 GB or more, and
  one longer than about 24 hours may not play. Books with a file of 2 GB or
  more are marked **Too big to play**, and books with a file over about 24
  hours **May be too long**. They still sync; split such a book into parts.
- A book you uncheck, or delete from Apple Books, is removed from the card at
  the next sync, as Finder does, even if it was your last one there. QueueSync only
  removes books it copied; anything else in `Audiobooks` is left alone.
- A book whose file you edit, to fix its tags or picture, is copied again at the
  next sync.
- On **stock firmware**, the tab explains that audiobook sync needs Q2 Pod. If the card
  still has audiobooks QueueSync copied under Q2 Pod, the tab also says how much
  and where, with **Show in Finder** (see the question *I switched firmware.
  What happens to my audiobooks, podcasts and photos?*).
- To add audiobooks to Apple Books, open Books and choose **File › Add to
  Library**. The tab reads Apple Books when you open it, so a book you add
  while it's showing appears when you come back to the tab. A sync always
  reads Apple Books first, so it never misses a book. While it reads, a ring
  and a count ("12 of 85 audiobooks") show how far it's got, on this tab, in
  the sidebar's Audiobooks browser and its footer, and in the sync sheet.
- **Wrong titles or authors?** Apple Books often names a book from its file
  name when you add it, and keeps that name even after you fix the file's
  tags. Turn on **QueueSync › Settings › General › Use the tags in audiobook
  files** to show the title and author saved in each book's file instead.
  The title is the file's album, or its title if the book is a single file;
  the author is its author, album artist or artist. Where a tag is missing,
  or the book is protected, Apple Books' name stays. The setting applies to
  the Books browser and every player, and changes neither your files nor
  Apple Books.
  - Books already on your player keep their folder's name. Only books
    copied after you change the setting get a folder with the new name.
  - **If you sync by author, look over the authors you've checked** after changing it.
    A book that moves from Unknown Author to its real author is no longer
    chosen by the Unknown Author checkbox, so the next sync would offer to
    remove it.

### Browse your audiobooks

While your Q2 (running Q2 Pod) has **Sync audiobooks** on, the sidebar has an
**Audiobooks** section with **Books**, below Music (**View › Audiobooks**,
**⌘6**). It lists the audiobooks in Apple Books as they relate to your Q2,
even when the Q2 is unplugged. It works like the Music browser:

- On the left, **All Books** and then each author, with an **On Q2** icon
  and how many books they have. Books with no author are under **Unknown
  Author**, at the end. Click one to see its books on the right.
- The **On Q2** column shows a green check (on your Q2), a grey arrow
  (copied at the next sync), a dash (not chosen), or an orange icon when
  the book can't be synced (a lock for protected books; others for not
  downloaded, files missing or unreadable). Hover over it for why. For an
  author, a teal half circle means some of their books are on your Q2.
- Click a column header (Title, Length, **On Q2**, and Author under
  **All Books**) to sort. **Size** is off at first: right-click the column
  headers to show it. A book's size is also in **Book Info** (below), and
  the Q2 page's Audiobooks tab lists sizes too. Sorting by **On Q2** puts books on your Q2 first,
  then the next sync, not chosen and can't be synced; click it again to see
  what isn't on your Q2 first. A book with no author says **Unknown
  Author** in grey and sorts last by Author. Drag column headers to
  reorder them, and right-click them to show or hide a column (**Title**
  and **On Player** always stay), as in the Music browser; QueueSync remembers. **Author**
  hidden there stays hidden under **All Books** too. **Search** with the field in the toolbar (**⌘F** puts the
  cursor there): it narrows both lists, and the counts on the left count
  only the books it finds.
- Double-click a book (or click **Book Info** in the toolbar, or press
  **⌘I**, or right-click it and choose **Show Info**) for a panel with its
  status, author, length, size and files in order, with **Show in Finder**.
  Right-click books for **Show in Finder** and **Copy Path** (the first file,
  for a book in several); **⇧⌘R** shows the selected books in Finder, too.
- Drag the divider between the authors and the books to resize the list.
  The list is the same width in every browser, and QueueSync remembers it.
  It stays put when **Book Info** opens; if the books then don't fit, they
  scroll sideways.
- The bottom of the sidebar shows how many books you have and their size,
  how many can't be synced, and whether Apple Books is OK to sync (see
  [The bottom of the sidebar](#the-bottom-of-the-sidebar)).
- The list is read when you first open it. After adding a book to Apple
  Books, click **Refresh Audiobooks** at the top right to see it. A sync also
  brings the list up to date, as it does for podcasts and photos that are on.

If a Q2's record of the card is from before this version, the list asks you
to connect it once so QueueSync can see which books are on it.

### Podcasts (Q2 Pod)

QueueSync copies the episodes the **Podcasts** app has downloaded to your Mac.
They go in the card's `Podcasts` folder, one folder per show, where Q2 Pod
lists them under **Library › Podcasts**: they remember your place and stay
out of your music and shuffle. Each file is named with the episode's date and
title, for example `Podcasts/The Daily/2026-11-27 - The Election.mp3`, the
same way the q2-podcasts app on the Q2 names them.

1. Click your Q2 in the sidebar, then the **Podcasts** tab.
2. The first time, click **Allow Access to Podcasts…**. A window opens at the
   Podcasts app's folder, already selected: click **Allow Access**. QueueSync
   only reads it, and remembers the permission.
3. Check **Sync podcasts onto** your Q2. Then, as in Finder, check
   **Automatically copy** and pick which episodes and which shows:
   **Automatically copy** [**all** / **3 most recent** / **all unplayed** /
   **5 least recent new** …] **episodes of** [**all podcasts** / **selected
   podcasts**]. **Unplayed** includes episodes you're partway through; **new**
   means not started. The rule counts only episodes downloaded to this Mac
   that can be synced, so **3 most recent** puts 3 of each show on your Q2.
4. Under **selected podcasts**, a **Shows** | **Episodes** bar appears, like
   the Audiobooks tab's Authors | Books. Choose shows under **Shows**: the rule
   copies from them, including episodes downloaded later. The Shows list
   is in A–Z order; click **Show** or **Episodes** (how many) to sort it.
5. **Episodes** lists every downloaded episode, newest first, with its
   show, date, length, size and, in the **Note** column (always shown),
   whether it's played or partway through, or why it can't be synced. The footer adds up
   the length of the episodes chosen, as on the Audiobooks tab. Click a column header to sort
   by it: **Show** groups the episodes by show, newest first within each.
   Episodes the rule copies are
   checked and dimmed. Check any other episode to copy it too, whatever the
   rule says: with **Automatically copy** off, only the episodes you check
   go. An episode that can't be synced shows no checkmark, even if you checked it
   before; it comes back if the episode can be synced again. The bar shows how many shows and episodes are checked; Episodes
   counts the rule's grey checkmarks too, so it matches the footer. With podcasts turned off,
   the checkmarks and counts stay, dimmed. **Deselect All**, at the bottom right, unchecks every show and every episode you
   chose by hand (the rule's episodes stay). The search
   box finds shows or episodes, whichever list is showing (**⌘F** puts the
   cursor there). **⌘**-click a box to check or uncheck everything listed.
6. Click **Apply**, as for music.

- **Only downloaded episodes are listed.** QueueSync doesn't download
  episodes: download them in the Podcasts app (by default it downloads the
  latest episodes of each show you follow).
- **Video and protected episodes can't be synced.** They're listed dimmed,
  with **Video** or **Protected (DRM)** in the **Note** column;
  click **can't be synced** at the bottom of the tab for the list. Video
  podcasts aren't synced. Protected episodes, such as some from paid
  subscriptions, only play in Apple's apps. An episode whose file is empty says
  **Empty file**: delete the download in the Podcasts app and download it again.
  One of 4 GB or more says **Too big for this card** while a FAT32 card is
  connected.
- **Played on the Q2 isn't played on the Mac.** QueueSync only reads the
  Podcasts app, never changes it, so an episode you finish on the Q2 stays
  unplayed on your Mac (see the [FAQ](#10-frequently-asked-questions)).
- An episode the Podcasts app no longer has downloaded, a show you uncheck, or
  an episode the rule no longer covers (played, say, or no longer among the
  most recent) and you haven't checked is removed from the card at
  the next sync, as Finder does. The preview says
  why for each one. QueueSync only removes episodes it copied: anything else in
  `Podcasts`, such as episodes the q2-podcasts app downloaded, is left alone.
  If an episode is already on the card under the same name (from
  q2-podcasts, say), QueueSync counts it as on the card and doesn't copy it
  again.
- An episode you check stays checked if the Podcasts app deletes its download:
  download it again and it syncs again.
- Settings from an earlier version carry over: **Unplayed only** becomes
  **all unplayed**, otherwise **all**.
- On **stock firmware**, the tab explains that podcast sync needs Q2 Pod. If the card
  still has podcasts QueueSync copied under Q2 Pod, the tab also says how much
  and where, with **Show in Finder** (see the question *I switched firmware.
  What happens to my audiobooks, podcasts and photos?*).
- A sync always reads the Podcasts app first, so it never misses an episode.
  While it reads each episode's length, a ring and a count ("40 of 300
  episodes") show how far it's got, on this tab, in the sidebar's Podcasts
  browser and its footer, and in the sync sheet.
- **Innioasis Y1 and Y2:** they keep your place only in their
  **Audiobooks** folder, podcasts included (Innioasis's FAQ), so QueueSync
  puts each show's folder in **Audiobooks**, beside your books, and they're
  listed in the player's Audiobooks app. A book and a show with the same
  name never share a folder: the second gets " (2)".

### Browse your podcasts

While your Q2 (running Q2 Pod) has **Sync podcasts** on, the sidebar has a
**Podcasts** section with **Episodes** (**View › Podcasts**, **⌘7**). It
lists the downloaded episodes as they relate to your Q2, even when the Q2 is
unplugged. It works like the Music browser:

- On the left, **All Episodes** and then each show, with how many
  episodes are downloaded and an **On Q2** icon. Click one to see its episodes on the
  right, newest first.
- Columns: **Title**, **Date**, **Played** (Played or In progress),
  **Length** and, last, **On Q2**, plus **Show** under **All Episodes**, and
  **Size**, off at first (right-click the column headers to show it). An
  episode's size is also in **Episode Info** (below), and the Q2 page's Podcasts
  tab lists sizes too. Click a column header
  to sort; **On Q2** puts episodes on your Q2 first (click again for what
  isn't). Drag column headers to reorder them, and right-click them to
  show or hide a column (**Title** and **On Player** always stay). **Show** hidden there
  stays hidden under **All Episodes** too. **Search** with the field in the toolbar (**⌘F** puts the cursor
  there): it narrows both lists, and the counts on the left count only the
  episodes it finds.
- The **On Q2** column shows a green check (on your Q2), a grey arrow
  (copied at the next sync), a dash (not chosen: neither the **Automatically
  copy** rule nor you choose it), or an orange lock, film or blank page when
  it's protected, a video or an empty file, or a warning triangle when it's
  too big for the card, and can't be synced. Hover over it for why. It
  follows the settings you've applied, not changes you haven't applied yet.
- Double-click an episode (or click **Episode Info** in the toolbar, or press
  **⌘I**, or right-click it and choose **Show Info**) for a panel with its
  status, show, date, played state, length, type, size and file, with
  **Show in Finder**. Right-click episodes for **Show in Finder** and **Copy
  Path**; **⇧⌘R** shows the selected episodes in Finder, too.
- Drag the divider between the shows and the episodes to resize the list.
  The list is the same width in every browser, and QueueSync remembers it.
  It stays put when **Episode Info** opens. **All Episodes** has the most
  columns, so with **Episode Info** open in a narrow window its episodes
  scroll sideways: the scroll bar shows briefly when that starts. Scroll,
  widen the window, or narrow or close the panel to see them all.
- The bottom of the sidebar shows how many episodes there are, their size,
  how many can't be synced, and whether the Podcasts app is OK to sync.
- The list is read when you first open it. After the Podcasts app downloads
  an episode, click **Refresh Podcasts** at the top right to see it.

### Photos (Q2 Pod)

QueueSync copies photos from your **Photos** library to the card's `Photos`
folder, where Q2 Pod shows them under **Photos**. Each album gets its own
folder (`Photos/Holiday/2026-07-01 IMG_1234.jpg`), which Q2 Pod shows as an
album; its **All Photos** shows every photo on the card.

1. Click your Q2 in the sidebar, then the **Photos** tab.
2. The first time, click **Allow Access to Photos…** and allow it in the
   macOS prompt. QueueSync only reads your library, and never changes it. If
   you choose **Limit Access** there, QueueSync only sees the photos you
   picked (the tab says so, with **Change…**).
3. Check **Sync photos onto** your Q2, then choose:
   - **All photos and albums:** every album of yours, plus the photos in no
     album, loose in `Photos` so they show in All Photos.
   - **Selected albums:** only the albums you check. The list is in the same
     order as the sidebar's Photos browser: **Favorites**, **Recently
     Added** and **Hidden**, then **Media Types** (Selfies, Portrait, Live
     Photos, Panoramas, Screenshots and more) and **My Albums** under
     headings. An icon before each name shows its kind, an album in a Photos
     folder shows the folder under its name, and the number on the right is
     its photo count. The **Search Albums** box finds albums. **⌘**-click a
     box under **Media Types** or **My Albums** to check or uncheck every
     album shown under that heading; on Favorites, Recently Added or Hidden
     it changes every album shown. **Deselect All**, at the bottom right,
     unchecks every album.
4. Options:
   - **Automatically include photos from** (Selected albums only): also copy
     the photos taken in the last week, month, 2, 3 or 6 months or year,
     loose in `Photos`, unless an album you chose already brings them.
   - **Only favorites:** only photos marked as favorites, within the albums
     chosen.
5. Click **Apply**, as for music. The bottom of the tab shows how many
   photos will be on the card and about how much space they take.

- **Copied for the Q2's screen.** Photos are made into JPEGs that fit
  750 × 580 (about 120 KB each), the right way up, with your edits and
  without location data. Photos stored only in iCloud are downloaded as
  they're copied, so the first sync can take a while. There's no
  full-size option: the Q2 only shows a photo fitted to its screen, and
  Q2 Pod skips photos over 6 MB or 4096 pixels across.
- **500 photos per album.** Q2 Pod shows at most 500 photos in an album
  and in All Photos, and at most 200 albums. Everything is still copied; the
  sync preview warns you, and the tab marks albums over 500 with an orange
  triangle.
- **A photo in two albums is copied twice**, once in each album's folder.
- **Hidden photos** are copied only when you check the **Hidden** album,
  never by All photos and albums.
- **People and Recently Deleted aren't listed.** macOS doesn't let other
  apps read them. Videos aren't synced.
- **Edited a photo?** The next sync replaces it on the card.
- A photo you deleted in Photos, an album you uncheck, or a photo that's no
  longer a favorite while **Only favorites** is on is removed from the card
  at the next sync, as Finder does. The preview
  says why for each one. QueueSync only removes photos it copied: anything
  else in `Photos` is left alone.
- On **stock firmware**, the tab explains that photo sync needs Q2 Pod. If the card
  still has photos QueueSync copied under Q2 Pod, the tab also says how much
  and where, with **Show in Finder** (see the question *I switched firmware.
  What happens to my audiobooks, podcasts and photos?*).
- A sync always reads your Photos library first, so it never misses a photo.
  The first read of a big library takes a little while, so QueueSync shows
  how far it's got with a ring and a count ("Reading Photos…",
  then "1,200 of 5,000 photos") on the Photos tab, in the sidebar's Photos
  browser and its footer, and in the sync sheet, with a smaller reminder
  that this happens once. The sidebar footer on your Q2's page says
  "reading… 1,200 of 5,000". If you quit before it finishes,
  it carries on from where it got to next time. After that, only photos
  added since are looked at closely, so it's quicker.
- **Other players with a photo viewer** get the same Photos tab, with
  photos sized for their own screen (twice its size), with no known per-album
  limits: the **Innioasis Y1** and **Y2** (in `Photos`, for the Photo App),
  the **Sony Walkman E390 series** (in Sony's `PICTURE` folder, beside your
  own photos there), the **Innioasis G3** (in Android's `Pictures` folder,
  beside your own pictures there, for its Gallery app; sized for a 480 × 800
  screen, which Innioasis doesn't confirm), and the **iPod (5th generation)**, **iPod classic**,
  **SanDisk Clip Zip** and **HiFi Walker H2 / Surfans F20** on Rockbox (in
  `Photos`, opened from **Files** in Rockbox's image viewer). The iPod mini
  and Clip+ on Rockbox have grey screens, so they get no photos. Each
  player's Help page says how to open them.

### Browse your photos

While your Q2 (running Q2 Pod) has **Sync photos** on, the sidebar has a **Photos**
section with **Albums** (**View › Photos**, **⌘8**). It shows your library as
it relates to your Q2, even when the Q2 is unplugged:

- On the left, **All Photos**, Favorites, Recently Added and Hidden, then
  your **Media Types** and **My Albums**, like the Photos app's sidebar. An
  icon before each name shows its kind (hover over it for the words), and
  an album in a Photos folder shows the folder under its name. Each album
  shows whether it's on your Q2 (**On Q2**, as in the Music browser: a
  green check, a teal half circle when only some of its photos are, a grey
  arrow when they go over at the next sync) and how many **Photos** it has.
- On the right, the album's photos: **Name**, **Date**, **Size** (in
  pixels) and **On Q2**, with a heart for favorites. Click a column header to sort;
  **On Q2** puts photos on your Q2 first (click again for what isn't).
  Drag column headers to reorder them, and right-click them to show or
  hide a column (**Name** and **On Player** always stay).
  **Search** with the field in the toolbar (**⌘F** puts the cursor there): it
  narrows both lists. An album found by its name shows all its photos; one
  found through its photos shows only those whose file name matches.
- The **On Q2** column is an icon, as in Music: a green check (on your Q2),
  a grey arrow (next sync) or a dash (not chosen); hover over it for the
  words. A photo in two albums is on the Q2 if either copy is. It follows
  the settings you've applied, not changes you haven't applied yet.
- Double-click a photo (or click **Photo Info** in the toolbar, or press
  **⌘I**, or right-click it and choose **Show Info**) for a panel with a
  preview, its status, date, size and the albums it's in. The preview uses
  what's on this Mac; nothing is downloaded from iCloud for it.
- Drag the divider between the albums and the photos to resize the list.
  The list is the same width in every browser, and QueueSync remembers it.
  It stays put when **Photo Info** opens; if the photos then don't fit, they
  scroll sideways.
- The bottom of the sidebar shows how many photos and albums there are, how
  long the library took to read, and whether Photos is OK to sync.
- The library is read when you first open it. A big library takes a while:
  after changing albums in Photos, click **Refresh Photos** at the top right.

### The browsers follow one player

The sidebar's browsers (Music, Books, Episodes, Photo Albums) always
compare with one player, and show only what's turned on for it:

- **A player is plugged in:** the browsers compare with it alone. The
  sidebar shows a browser only for each kind turned on for it on its page
  (**Sync music onto …**, **Sync audiobooks onto …** and so on), Music
  included. With two players plugged in, the one showing counts.
- **The player button:** to the right of each browser's title, a button
  with the player's icon and name (e.g. **Artists | Hiby-R1 ⌄**) names the
  player the browsers follow. With players plugged in, its menu lists them,
  and choosing one switches to it, as clicking it in the sidebar does, but
  you stay in the browser you're in. With nothing plugged in, it lists
  every player QueueSync has read, and choosing one compares with it; it
  starts on the player you unplugged last, so unplugging doesn't change what
  you see. Players with the same name also show when they last synced, and a
  player with built-in memory and a card is listed once for each drive
  (**Y2 · Built-in**, **Y2 · Card**). With nothing else to choose, it's greyed out but still names the
  player. It only changes what's compared: what syncs is chosen on a
  player's page, while it's connected.
- The column showing what's on the player, the **On Player** column, has
  a **headphones** icon as its header in every browser, so it stays narrow
  and the same width whatever the player is called; the player button names
  the player, and so does the header's tooltip ("On Sam's iPod"). It's
  always shown: it can't be hidden. While the player is unplugged, the window's subtitle says
  as of when.
- If the browser you're in goes away (you picked a player that doesn't sync
  it, say), QueueSync shows the first browser still in the sidebar. When
  nothing is turned on for the player, the window says where to turn
  something on.
- Before any player has been read, the sidebar shows only **Connect Your
  Player**.
- A browser that's turned on but has nothing to show stays, with a message
  (for Music: add music in the Music app).
- **Two tips** point things out, once each (the player's page has two
  more): **What's on your player**, at the
  **On …** column the first time a browser shows a player's marks,
  and **Switch players**, at the player button the first time it has another
  player to choose. Click **×**, or anywhere else, to close one; it doesn't
  come back.

### Browse your Music library

The **Music** section of the sidebar (Artists, Albums, Genres,
Playlists) shows your library as it relates to your Q2, even when the Q2 is
unplugged:

- a green **checkmark**: on your Q2; a teal **half circle**: partly on it;
  a grey **arrow**: chosen, and copied at the next sync; a **dash**: not
  chosen, as in the songs' **On Player** column. The Books, Episodes and Photo
  Albums browsers' lists show the same. **On Player** is the last column in
  every list and table, at the right edge. If you moved columns before,
  **View › Reset Window Layout** puts it there. With an info panel open in a
  narrow window, scroll sideways to see it.
- **Artists**, **Albums** and **Genres** start with **All Songs**: your whole
  library, by artist. While you search, it lists every song found. It stays
  on top however the list is sorted, as **All Books**, **All Episodes** and
  **All Photos** do.
- The list on the left opens in A–Z order. Click a column header to sort
  it: the name (click again for Z–A), **On Player** (all on the player
  first, then partly on it, the next sync,
  not chosen, and nothing that can be copied), or the count (Songs, Books,
  Episodes, Photos). The selected row stays selected. In Photo Albums,
  **Media Types** and **My Albums** each sort on their own, under their
  headings.
- In **Playlists**, an icon before each name shows its kind: a list for a
  playlist, a gear for a smart playlist. Hover over it for the kind.
- In **Playlists**, the songs' first column is **Order**: each song's place
  in the playlist (1, 2, 3…), in the order Music lists it and your player
  gets it. A song that's in the playlist twice has two places. While you
  search, the songs found keep their places in the whole playlist. In the
  other browsers the column is **#**, the song's track number.
- Hover over an icon for the numbers, with how many can't be synced, as in the
  Books and Episodes browsers. Or select the row: each song's
  **On Q2** column shows a green check (on your Q2), a grey arrow (comes at
  the next sync), a dash (not chosen), or an orange icon when the song can't
  be synced (iCloud only, copy-protected, file missing…; hover for why, or
  open **Song Info**). An orange hand means QueueSync needs access to the drive
  or folder the song is on (see "Choose what to sync"). For a missing file it says where it went: in the
  Trash, on a drive that isn't connected, or moved or deleted.
- An artist's songs are listed album by album (albums in A–Z order, as on
  the Q2), each album in track order. A genre's songs are listed by album
  artist, then album, then track. Click a column header to sort another way
  (**On Q2** puts songs on your Q2 first, then the next sync, not chosen and
  can't be synced; click again for what isn't on your Q2 first); click **#**
  (**Order** in Playlists) to go back to the album or playlist order, and
  again to reverse it. Drag column headers
  to reorder them or their edges to resize them; QueueSync remembers.
- Drag the divider between the list and the songs to resize the list, wider
  or narrower, but not so narrow that its columns are cut off. The list is
  the same width in the Music, Books, Episodes and Photos browsers, so
  switching between them doesn't move it, and QueueSync remembers it. It
  stays put when an info panel opens: the table on the right narrows
  instead, and if its columns no longer fit, it scrolls sideways, as in
  Apple Music. Its scroll bar shows briefly when that starts, so you know
  there's more to the right.
- Want the window as it first opened? Choose **View › Reset Window Layout**.
  It puts everything back to its starting size: the window (1280 × 800,
  less on a shorter screen, centered on its screen; not while it's full
  screen), the sidebar, the list in every browser, and the columns of every
  browser's table, including any you moved or hid.
  How each table is sorted stays as it is.
- Double-click a song (or click **Song Info** in the toolbar, choose
  **View › Show Song Info** (**⌘I**), or right-click a song and choose
  **Show Info**) to open a panel on the right with everything about the
  selected song: artwork, whether it can be copied and whether it's on your
  Q2, its tags (year, genre, composer…), its file (kind, size, bit rate,
  sample rate, where it is on your Mac, with **Show in Finder**), and plays
  and dates from Music. The panel follows your selection and stays open until
  you double-click a song again, click **Song Info** again or choose **View ›
  Hide Song Info** (**⌘I**).
- Hover over a song's title to see where its file is on your Mac, or
  right-click songs for **Show in Finder** and **Copy Path**. **File › Show
  in Finder** (**⇧⌘R**) does the same for the selected songs. More columns
  are off at first: **Year**, **Size**, **Bit Rate**, **Kind**, **Plays**,
  **Date Added** and **File**. Right-click the column headers to show them,
  or to show and hide other columns (**Title** and **On Player** always
  stay). Their values come from your Music
  library, as in **Song Info**: for a converted song, Size, Bit Rate and Kind
  describe the file on your Mac, not the copy on your player.
- Right-click an artist or album for **Show in Finder**. It's dimmed when the
  songs are too spread out to show in one Finder window, as for most genres
  and playlists.
- **Search** with the field in the toolbar (**⌘F** puts the cursor there).
  The list keeps the items whose name matches what you type (on Albums, the
  album artist counts too), and those holding a matching song: by title,
  artist, album artist or album. An item found by its name shows all its
  songs; one found only through its songs shows just those. Every word has to
  match, in any order ("help beatles"), and capitals and accents don't
  matter. The song counts and marks on the left still cover the whole item.
  Clear the field to see everything again; switching to another list clears
  it too.

These marks come from QueueSync's record of the card from the last time it was
connected; the window's subtitle says which Q2 and when. If the card was
changed elsewhere since (on the Q2 itself or another Mac), they catch up the
next time you connect it.

**Export a song list.** Choose **File › Export Song List…** to save a CSV (for
Excel or Numbers) of the songs on your Q2 and those chosen for the next sync,
with title, artist, album, genre, year, length, size and format, and whether
each is **On Q2** or **Next sync**. It uses the same record of the card as the
marks above, so it works without the Q2 connected. The save window starts in
Documents, then in the folder you last exported to.

### The bottom of the sidebar

The box at the bottom of the sidebar always describes your Mac's libraries,
never what's on your Q2, and its header says so: **Music on This Mac**,
**Audiobooks on This Mac**, **Podcasts on This Mac** or **Photos on This
Mac**, and **On This Mac** on your Q2's **General** tab.

The last line says how long the last read took, unless a sync read Audiobooks,
Podcasts or Photos itself.

On your Q2's **Music**, **Audiobooks**, **Podcasts** and **Photos** tabs, the
box is about that tab's library, the same as in its browser, even if you
haven't turned it on for the Q2.

On the **General** tab, the box has one line for each place
this Q2 syncs from (**Music**, **Audiobooks**, **Podcasts**, **Photos**, the
same names as the capacity bar), with its count on the right, for example
**Music** 1,200 songs or **Audiobooks** 12 audiobooks. The icon in front shows its state: a green shield
when it's OK to sync, a spinner while it's being read, a gray dashed circle
when it hasn't been read, and a red shield when something's wrong. Hold the
pointer over a line to see how long the last read took. Click a line to
browse it (Artists, Books, Episodes or Albums). On those pages, the bottom of the
sidebar has more detail about that place instead, such as the Music
library's song and playlist counts (playlist folders aren't counted, as on
the Q2 page's Music tab).

If QueueSync can't read a library, the box says why in a few words:

- **Not allowed yet:** QueueSync hasn't been given access. Allow it on that
  library's tab.
- **Access is off** (Music and Photos): QueueSync is turned off in System
  Settings › Privacy & Security.
- **Couldn't be read:** something else went wrong, such as a Music library on
  a drive that isn't connected.

For the last two, hold the pointer over the words for the full message. A list
that was read before stays on screen when reading it again fails.
Without the Music library, a sync with Music on stops. Without one of the
others, that kind of content on the card isn't changed, unless you've turned it
off for the player: then the next sync removes it.

**OK to sync** means QueueSync trusts what it read. Songs or books with
missing files don't change that. If something is wrong, the box shows a red
icon and the reason instead, and the next sync leaves that kind of content on
the card as it is:

- **Music:** the library has no songs. The sync stops.
- **Books:** Apple Books' folder can't be reached. Audiobooks on the card
  aren't changed.
- **Podcasts:** the Podcasts app's database or downloads folder is missing.
  Podcasts on the card aren't changed. No downloaded episodes at all is fine:
  the Podcasts app deletes played downloads by default.

Songs and audiobooks whose files are missing or empty don't stop anything,
however many there are: they're listed under **Can't Sync**, their copies on
the card stay, and the rest syncs. The same goes for songs on a drive that isn't
connected, and for songs QueueSync needs access to (**Needs access** in the
box).

If Photos has no photos at all, the photos already on the card aren't changed
either, and a line in **Ready to Sync** and **Sync Complete** says so. To take
them off, click **Turn Off Photos** on this Q2's **Photos** tab.

If Apple Books' list of books is missing or damaged, as on a Mac where Apple
Books was never opened, the audiobooks on the card aren't changed, and a line
says so there too. With a list that's just empty, they're removed like any book
you deleted.

---

## 4. Run a sync

1. Click **Sync** (or **Apply**, if you've just changed your choices). With
   **Sync Now** chosen in the button's menu, there's no preview unless
   something needs you: the sync starts as in step 5.
2. QueueSync reads your Music library, Apple Books, the Podcasts app and your
   Photos library (whichever this Q2 syncs), checks
   the card, and shows a **preview**. Until then the sheet stays the same
   size and says **Getting ready to sync…**. A step that takes longer than
   about a second is named, such as **Reading Music…**; quicker ones
   aren't. Where QueueSync can count as it goes (your
   Music library, Apple Books, the Podcasts app, your Photos library and
   the card check), a ring fills with the percentage inside and the count
   underneath, such as "4,120 of 10,300 songs" or "12 of 85 audiobooks".
   The start of the Music read shows a spinner, since Apple doesn't say how
   far it's got; while the card is first looked through, a count of the
   files found so far climbs under the spinner. The **preview**
   starts with one big number per action, every kind added up: **Add**,
   **Update** and **Remove** always, **Rename** and **Can't Sync** only
   when this sync has some. A 0 is greyed out. Click a number to see only
   that action in **Details** (it opens if it's closed); the number gets a
   band in its colour. Click it again, or close Details, to see everything.
   Under the numbers, a line names songs converted on the way, and songs,
   playlists and covers to forget (already gone from the card), when there are any; one line says how much the sync adds and how
   much will be free afterwards (without the space QueueSync keeps
   **Reserved**, as in the capacity bar), or, in red, by how much it doesn't fit
   (a red message below it says when only an update is short of room, see
   "The card is full" in [section 10](#10-frequently-asked-questions));
   and one says what's already on the card and what's only on the card.
   When there's nothing to copy or remove, the sheet says **Already Up to
   Date** instead, and names anything you chose that can't sync
   ("Everything you chose is already on the card, except 3 audiobooks that
   can't sync."). If a library couldn't be read, it says **Can't Check
   Everything**, since something in it may still need syncing. On a first
   sync with a card, a line says that files
   already on the card that match your library are recorded, not copied
   again. From then on, QueueSync keeps track of what it puts there; other
   files are left alone unless you choose otherwise. Warnings come next, one
   short line each: why **Sync Now** or an automatic sync stopped here, a
   before-sync script that went wrong (the sync
   continues anyway), or songs also chosen for the player's other drive.
   If audiobooks, podcasts or photos are switched on for the player but
   QueueSync may not read them on this Mac, their line has an **Allow
   Access…** button (**Open System Settings…** if you turned Photos off for
   QueueSync). Once you've allowed one, click **Check Again** to include it,
   or click **Sync** to go ahead without it. Until you allow it, what's on
   the card of that kind stays as it is.
   If something needs your choice (files only on the card, playlists
   waiting to be imported), one rounded box below asks.
   Click **Details** (in your accent colour, blue unless you've chosen
   another) for every change, song by song, in a list under the numbers;
   the numbers stay where they are, so in a small window the list is
   shorter. The sheet is never taller than the window it hangs from. When
   there's nothing to list, there's no **Details**. The list starts with a
   table: one row per kind of content with something to do (**Songs**,
   **Audiobooks**, **Podcasts**, **Photos**, **Playlists**, **Covers**)
   and a column for each of the five actions, an icon and a number in each
   cell. A 0 is greyed out: the action can happen for that kind, but this
   sync has none. A dash means it can't happen for that kind (audiobooks
   are never renamed, for example); hold the pointer over it to see why.
   **Add** means it isn't on the card now: it's new, or it was deleted there,
   in Finder, say. **Update** means the card has it and it's copied again,
   because it changed in your library or on the card, or its cover changed.
   An audiobook with only some of its files missing is an **Update**.
   Then the lists, grouped by what happens: everything added, then
   updated, renamed, removed, what can't sync, the extra files on the card,
   and notes; within each, songs, audiobooks, podcasts, photos, playlists,
   covers. Each heading says what happens and to what (**Add Songs**,
   **Update Playlists**, **Remove Audiobooks**, **Songs That Can't
   Sync**), on a pale coloured band with a symbol in the same colour: green
   for what's added, blue for updates and renames, red for what's removed,
   and grey for the rest. How many there are is at the right end. Click a
   heading to close or open its list. QueueSync remembers whether you left
   Details open. While Details is open, the **Filter list** box at the
   right of the Details line (**⌘F**) narrows every list by title, artist,
   album, show or path. Each heading then says how many of its items
   match, such as "12 of 9,214"; the numbers above the lists stay the same.

   <p align="center">
     <picture>
       <source media="(prefers-color-scheme: dark)" srcset="images/details-dark.png">
       <img src="images/details-light.png" alt="The Ready to Sync preview with Details open" width="700">
     </picture>
   </p>

3. **Nothing changes until you click Sync** (or **Sync and Remove …**, see
   below) on the preview. Click **Cancel** to leave the card as it is.
4. **What you no longer sync is removed,** as Finder does: songs,
   audiobooks, podcast episodes and photos QueueSync put on the card that
   you unchecked, turned off, or that are gone from your Mac. They're in red
   in the counts, under **Remove Songs**, **Remove Audiobooks** and so on,
   and the button reads **Sync and Remove** with the number of items.
   They're deleted from the card only: choosing them again puts them back at
   the next sync. Each item to remove says why, in one short line: **Not
   chosen**, **Unchecked in Music**, a format the player can't play, the
   kind turned off for this player, no longer in Music, Apple Books,
   Podcasts or Photos, or, for podcasts and photos, no longer covered by
   **Automatically copy** or **Automatically include photos from**. Every
   item also shows where it is on the card. A playlist's file
   can also go because the playlist **Has a new name** (a file with that name
   takes its place) or is **Over the playlist limit** of the player.
   Every row shows its action's icon: a green plus for what's added, blue
   arrows for updates, a red minus for removals. Playlists only include
   songs that are on the card (a song only in iCloud is left out). The
   **Playlists** heading shows only for a player you import playlists on:
   its own step to load them and, if there are any, the playlist files
   QueueSync didn't write that it will import too. Playlist files
   QueueSync didn't write are always left alone.

   **Cleaning up the card:** files QueueSync didn't put there get one row.
   When they're all one kind (not put there by QueueSync, or extra copies
   of songs in your library), the row says so,
   for example "3 songs on the card weren't put there by QueueSync.", and
   its menu has every choice: **Leave All on Card** (the starting choice),
   **Move All to Mac** (not for extra copies), **Delete All from Card** and
   **Choose Individually**. With both kinds, the row reads, for
   example, "Clean up the card: 53 extra files." Its menu offers
   **Leave All** or **Delete All**, and shows **Custom** when you've chosen
   differently for each kind; **Review…** gives each kind its own menu,
   with those same four choices. Once any will be deleted, the row
   turns red and says what, for example "Delete from the card: 3 extra
   files."
   With **Import only new or changed playlists** on, the
   same rounded box may also ask about playlists still waiting in the import folder.
   Check **I imported them on the Q2** only if you did (see
   [Update the library on your player](#6-update-the-library-on-your-player)).
5. Click **Sync**. A progress bar shows what's being copied, such as "1.2 GB
   of 8.4 GB · 120 of 431 items" (songs, books, episodes and photos, as in
   the preview; with photos the size reads "of about", since each photo's
   size is known only once it's made), with an estimate and the copying speed, such as
   "About 12 minutes remaining · 38 MB/s", after about 10 seconds. Both follow the
   average speed so far, so they stay steady when large files (audiobooks,
   say) are copied. While songs are converted or photos are made, the speed
   can depend on your Mac more than on the card. If covers are on, they're
   added after the music: the window then reads **Adding Covers…**,
   with its own progress bar, "Cover 12 of 950", and its own estimate once
   a few covers are done. Until then, the line under the bar notes "then
   950 covers". Covers of albums you removed are removed just before, as
   **Removing Covers…**, with "Removing cover 12 of 180". You can click
   **Cancel** at any time; what was already copied stays on the card, and the
   next sync carries on where it stopped. The window then reads **Sync
   Cancelled** and says what was copied. Playlists naming a song the sync
   renamed or converted are written again first, so the player still finds it.

   If you quit QueueSync while it syncs, it asks first. **Quit Anyway** stops
   the sync as **Cancel** does, then quits, usually within a few seconds.

   <p align="center">
     <picture>
       <source media="(prefers-color-scheme: dark)" srcset="images/syncing-dark.png">
       <img src="images/syncing-light.png" alt="A sync in progress, with a progress bar and the song being copied" width="700">
     </picture>
   </p>

6. When it's done, you'll see **Sync Complete** with the name of your Q2, a
   summary such as "12 songs
   added, 1 updated, 3 podcast episodes added" (kinds with nothing to do
   are left out), and numbered steps for what
   to do next on your Q2 (see
   [Update the library on your player](#6-update-the-library-on-your-player)). Once
   you know them, check **Don't show these steps again**: from the next sync, the steps
   for ejecting and updating the library are left out for this Q2. Steps for
   playlists and covers still show when they're needed. It's the same setting
   as **Show what to do next after a sync** on your Q2's **General** tab,
   which brings them back. Then choose:
   - **Eject**: ejects the card and closes the window.
   - **Done**: closes the window and keeps the card connected, for example to
     sync again.
   - **Verify Card…**: checks every file on the card first (see "Verify the
     card" below; eject when it's done).

   If some items couldn't be copied, the title is **Sync Finished with
   Problems** and they're listed; everything else was synced. **Sync Stopped**
   means that something, such as a full card, ended the sync early, and the
   window says what.

   If a file was deleted from your Mac before its turn came, it's skipped, and
   the summary says so: "3 podcast episodes were no longer on your Mac". On a
   long sync, the Podcasts app may do that by itself. It's the same for songs,
   audiobooks and photos, and nothing needs fixing: an older copy on the card
   stays, and the next sync reads your libraries again.

   The window only closes on **Eject** if the card was ejected; if it
   couldn't be, a message says why. If you eject it another way (the menu bar
   or a notification) while the window is open, the steps stay there until you
   click **Done**.

   <p align="center">
     <picture>
       <source media="(prefers-color-scheme: dark)" srcset="images/complete-dark.png">
       <img src="images/complete-light.png" alt="The Sync Complete window, with a summary and what to do next on the iPod" width="700">
     </picture>
   </p>

Every sync is recorded in a log. Click the **Show Logs in Finder** link on the
result to open a Finder window with the log selected, or go to your Q2's **General** tab › **Card** › **Show Logs in Finder**.

**Where things go on the card:**
- Music: `Music/Artist/Album/`, each file named "01 Title". A title that ends in
  an audio extension ("Custard Pie.mp3", from an old rip) loses it in the file
  name, so it isn't shown twice; the title in Music doesn't change. When you
  rename an artist, album or song in Music, its folder and file follow at the
  next sync, even if only the capitals change. If Music spells one artist or
  album in two ways ("AC/DC" and "Ac/Dc"), the card has one folder for both, and
  it keeps the spelling it has until all their songs agree.
- Playlists: `_explaylist_data/`.
- Audiobooks (Q2 Pod): `Audiobooks/`, one folder per book.
- Podcasts (Q2 Pod): `Podcasts/`, one folder per show.
- Photos (Q2 Pod): `Photos/`, one folder per album. When you rename an album in
  Photos, its folder is renamed at the next sync, with everything in it, and
  nothing is copied again. **Ready to Sync** lists the old and new name under
  **Rename Photo Albums**. If the card already has a folder with the new name,
  " (2)" is added.
- QueueSync's own records: a hidden `.queuesync` folder.

QueueSync never touches the Q2's own files and folders.

**Covers (on by default):** Apple Music often keeps artwork
in its own library rather than inside the song files, so the Q2 would show no
cover. With **Add covers** on (your Q2's **General** tab), QueueSync puts a
`cover.jpg` in each album folder, made from the album's artwork in Apple
Music (resized to at most 1000 pixels, in a format the Q2 reads quickly).
On Q2 Pod, each audiobook's and each show's folder gets one too:
- An audiobook's cover is the picture inside its file. Apple Books keeps no
  other cover for audiobooks that QueueSync can read, so a book whose file has
  no picture gets no cover.
- A show's cover is its artwork in the Podcasts app, which keeps a copy on
  your Mac. Nothing is downloaded. A show whose artwork the Podcasts app
  hasn't kept gets its cover once the app has it again.

The preview lists them under **Covers**. **Book Info** and **Episode Info**
show the same pictures.
- Your libraries are only read, never changed.
- A `cover.jpg` or `folder.jpg` you put there yourself is never replaced or
  removed, even one that takes the place of QueueSync's `cover.jpg`. If you add
  it while a sync is open, the result says your picture was kept.
- When an album, book or show leaves the card, its cover goes too. The
  preview counts it under **Covers** and lists it under **Remove Covers**,
  and the **Sync and Remove** button's number includes it.
- When none of an album's songs has artwork in Music anymore, the cover
  QueueSync made for it goes too. It stays while one of the album's songs that
  you chose has a missing or empty file, one that can't be read or has a
  picture inside, or is only in iCloud, since QueueSync can't be sure then.
- Turn it on any time: the next sync adds covers for everything already on
  the card. Turn it off and the next sync removes the covers QueueSync added
  (listed under **Remove Covers** in the preview, with the reason **Covers
  are turned off for this player**). They also go, with the reason **This
  player doesn't use cover files**, when you change a custom player to **Art
  embedded in each song**, or when the player gets a firmware that has no covers.

**Players that show only the art inside songs.** Some players, such as the
Innioasis Y1 and Y2, the Snowsky Echo Mini and Echo, and the Fosi Audio DAP Neo, ignore a `cover.jpg` and show only artwork stored
inside each song file. For those, **Add covers** puts the album's cover from
Apple Music *inside the copy* of each song that has no artwork of its own:
- Songs that already have artwork are copied as they are. Their artwork is
  never shrunk or replaced.
- The songs on your Mac never change: only the copy on the player gets the
  picture.
- This works for AAC (`.m4a`) songs, including songs converted to AAC on
  the way, MP3 songs, and songs converted to FLAC. An MP3 with no tag, or an old ID3v2.2 tag, gets
  an ID3v2.3 tag with the cover; an ID3v2.3 or v2.4 tag keeps its version.
- Turning it on copies the songs without artwork again at the next sync,
  each with a cover inside (the preview lists them under **Update** with
  the reason **New cover**). That adds about 75 KB per song. Turning it off
  copies them again without (**Cover removed**). A new picture for an album
  in Apple Music updates its songs the same way. If the file of the song the
  picture came from goes missing, or is only in iCloud, the covers on the
  player stay.
- If an album's picture can't be read during a sync, its songs are copied
  without it, and the next two syncs try again.
- No `cover.jpg` files are written for such a player, and any QueueSync
  wrote before are removed.

**Artwork added or replaced later.** Add artwork in Music (Get Info ›
Artwork) and your next sync brings it to the player. Replacing or
deleting the artwork of a file that's locked on your Mac isn't
noticed: Music keeps that picture in its own library and changes nothing
QueueSync can compare. For WAV songs Music does the same, so QueueSync looks at
their picture itself at each sync, and replaced or deleted artwork is noticed.

**Lyrics.** Lyrics inside a song (Music's Get Info › Lyrics) stay inside its
copy on the card, including songs converted on the way. Whether they show
depends on the player: Rockbox, for one, shows lyrics inside MP3s only.

**Other tags in converted songs.** A song converted on the way keeps its
tags too, not just the title, artist, album, genre, composer, year, track
and disc. From your library: the number of tracks ("track 3 of 12"), the
sort names (Music's Get Info › Sorting, so "The Beatles" can be filed under
B), grouping, comments and BPM. From the song file: work and movement,
ReplayGain (which Rockbox uses for even volume), copyright, label, ISRC and
MusicBrainz IDs; WAV and AIFF files carry none of these. Your rating, play
count and Start/Stop times stay in your library, because they aren't tags
in the file. Songs already on the card keep their old tags until
they're copied again.

**Refresh Cover Flow after covers change (Q2 Pod).** Cover Flow keeps its
own cache of album covers, so after a sync that adds or removes album covers
(for example after turning the setting on or off), the Sync Complete window
adds one step to refresh it: after you update the library as usual, choose
**System settings › Display › Coverflow › Refresh Coverflow**, then open
**Cover Flow**. Book and show covers aren't in Cover Flow, so they don't add
this step.

- Refreshing Cover Flow doesn't rescan your music, so it doesn't replace
  updating the library.
- The covers rebuild when you open Cover Flow. **Refresh Coverflow** also
  redoes the album covers in Library.
- Since Q2 Pod 1.4.3 there's no Refresh tile at the end of Cover Flow; this
  setting replaces it.

If covers don't rebuild:
- The card needs at least **16 MB free**; below that, nothing is built.
- An album showing a **grey disc** had artwork that restarted the Q2 while
  Cover Flow was preparing it. Refresh Coverflow tries it again; if it keeps
  happening, check that album's cover file.
- As a last resort you can delete the hidden `.coverflow` folder at the root
  of the card from your Mac (press ⌘⇧. in Finder to see it). Q2 Pod's docs
  call it the cover cache but don't say deleting it equals a refresh, so
  use the menu option first.

### Run your own scripts

QueueSync can run scripts of yours before or after a sync: to save a log, say,
or bring something back from the player. It only runs them; what they do is up
to you. **Scripts can do things QueueSync can't, including change your files and
your Music library**, so add only ones you trust.

1. Open **QueueSync › Settings › Scripts** and click **Open Scripts Folder**.
2. Put your script in that folder. It can be an AppleScript (`.applescript`,
   `.scpt`) or a shell script. A shell script must be marked as executable: in
   Terminal, type `chmod +x ` (with the space), drag the script in, and press
   Return.
3. Back in QueueSync, choose when it runs: **Before sync** or **After sync**.
   Every script is **Off** until you choose. QueueSync warns you before it
   turns one on; click **Turn On** if you trust it. With more than four
   scripts, the list shows a scroll bar and scrolls.

To remove a script, delete it from the folder.

- **Before sync** scripts run first, then QueueSync reads your library, so the
  review includes anything they changed.
- **After sync** scripts run when the copying ends, even if there was nothing
  to copy, and before any automatic eject. They don't run if the sync was
  cancelled, stopped, or the player was disconnected.

Scripts run one at a time, in name order, once per sync. **Skip** stops waiting
for one, but can't stop the script itself. A script that fails doesn't stop the
sync; QueueSync shows its name and what went wrong. The first time a script uses
the player or another app, macOS may ask you to allow it; the message names
QueueSync, not the script. For the player it says QueueSync "would like to
access files on a removable volume", a question that can also come up for songs
you keep on a drive, and that scripts you turned on may read or change files
there. Click **Allow** if you trust your scripts.

An automatic sync waits up to 2 minutes for each script, as nobody may be there
to answer its questions. If you skip an After script, or it takes too long,
QueueSync doesn't eject the player by itself, since the script may still be
using it; if you'd chosen **Eject**, the notification says why it stayed
connected.

Each script is given these, in order (`on run argv` in AppleScript, `$1`, `$2`…
in a shell script):

| | What | For example |
|---|---|---|
| 1 | When it's running | `before` or `after` |
| 2 | How the sync started | `manual` or `automatic` |
| 3 | The player's name, as QueueSync shows it | `IPOD` |
| 4 | Where the player is (then any other drives it has) | `/Volumes/IPOD` |

**To run a script for one player only**, have it check the name. For a player
named IPOD, start a shell script with:

```sh
#!/bin/sh
[ "$3" = "IPOD" ] || exit 0
```

or an AppleScript with:

```applescript
on run argv
	if item 3 of argv is not "IPOD" then return
	-- what the script does
end run
```

If you [rename the player](#naming-your-players), change the name in the script too.

---

## 5. Music that's only on the card

If the card has music QueueSync didn't put there, the preview lists it under
**On Card Only**, in two groups:

- **Not Put There by QueueSync**: music copied by hand or by another app.
- **Already in Your Library**: copies of songs your library has (see below).

Songs QueueSync synced that you've since deleted from Apple Music aren't
listed here: the sync removes them, like anything you no longer sync.

To sort them, QueueSync opens these files on the card while the sheet says
**Checking the …**. It does so on every sync, so a great many of them make
the check take longer. First the
card is looked through, with a count of the files found so far under the
spinner, for example **1,240 files**. While files
are opened, a ring shows how far it has got, with **Checking songs on the
iPod…** and the count under it, for example **400 of 2,600 songs**. **Cancel** stops the check; QueueSync finishes the
file it's reading, then stops.

Nothing happens to them unless you choose. The box at the top of the preview
has one pop-up per group:
**Leave All on Card** (the default), **Delete All from
Card**, or **Choose Individually**. Only with
**Choose Individually** (which opens Details) does each album and song get
its own pop-up (an album
whose songs differ shows **Mixed**). Songs are listed by album; click an album
to see its songs. Hover over a song to see its path on the card, or
right-click it to copy the path. The choices are:

| Choice | What happens |
| --- | --- |
| **Leave on Card** (default) | Nothing. |
| **Delete from Card** | Deleted for good. You'll be asked to confirm. To keep a song, copy it to your Mac in Finder first. |

A line under the heading counts what you've chosen (deletes in red), and
the **Sync** button says how many files it will delete.

**A new song with an old song's name.** When you replace songs in Music
(for example **File › Convert › Create AAC Version** of Apple Lossless songs,
then delete the originals), the sync removes the old song and gives the new
one its name. Only a file QueueSync didn't put there can be in the way:
while you keep it, the new song is copied next to it with " (2)" added, so
nothing you keep is overwritten. Choose **Delete from Card**
for that file and the new song gets the plain name. The **Add**
list in Details shows the name each song will get with your current choices.

**Music you copied to the card yourself** (in Finder, say) is recognized on
the first sync. A file in the card's `Music` folder that's the same song as
one you sync (same title, artist and length) and exactly the same file (same
size) isn't copied again: QueueSync takes it over and moves it into its own
folder layout. Other copies of songs you sync (a different encoding, or
outside the `Music` folder) are listed under **Already in Your Library**;
clear them all at once with **Delete All from Card**. The songs stay in your
library; only the copies on the card are deleted.

---

## 6. Update the library on your player

After every sync, your player needs to find the new music on the card, and
on some players you import the playlists. The Sync Complete window lists the
steps for your player and its firmware that apply to that sync: the playlist
step only when playlists are ready to import, and the Cover Flow step only
when covers changed. **Don't show these steps again** there hides the steps for
ejecting and updating the library, for that player only. To see them again,
turn on **Show what to do next after a sync** on the player's **General**
tab, under **Sync Complete**. Each player's page has them:
[Shanling Q2](guide/players/shanling-q2.md#update-the-library-on-your-q2),
[HiBy R1](guide/players/hiby-r1.md#update-the-library-on-your-r1),
[Sansa Clip+](guide/players/sansa-clip-plus.md#update-the-database-on-your-clip),
[Sansa Clip Zip](guide/players/sansa-clip-zip.md#update-the-database-on-your-clip-zip),
[iPod](guide/players/ipod-video.md#update-the-database-on-your-ipod),
[iPod classic](guide/players/ipod-classic.md#update-the-database-on-your-ipod),
[iPod mini](guide/players/ipod-mini.md#update-the-database-on-your-ipod),
[HiFi Walker H2 / Surfans F20](guide/players/hifiwalker-h2.md#update-the-database-on-rockbox),
[Innioasis Y1](guide/players/innioasis-y1.md#update-the-library-on-your-player),
[Innioasis Y2](guide/players/innioasis-y2.md#update-the-library-on-your-player),
[Snowsky Echo Mini](guide/players/snowsky-echo-mini.md#update-the-library-on-your-player),
[Snowsky Echo](guide/players/snowsky-echo.md#update-the-library-on-your-player),
[Snowsky Disc](guide/players/snowsky-disc.md#update-the-library-on-your-player),
[Snowsky Echo Nano](guide/players/snowsky-echo-nano.md#update-the-library-on-your-player),
[Shanling M0 Pro](guide/players/shanling-m0-pro.md#update-the-library-on-your-player),
[Shanling M1 Plus](guide/players/shanling-m1-plus.md#update-the-library-on-your-player),
[HiBy R3 II (2025)](guide/players/hiby-r3ii-2025.md#update-the-library-on-your-player),
[HiBy R3 Pro II](guide/players/hiby-r3proii.md#update-the-library-on-your-player),
[TempoTec Variations V1](guide/players/tempotec-variations-v1.md#update-the-library-on-your-player),
[TempoTec V3 Blaze](guide/players/tempotec-v3-blaze.md#update-the-library-on-your-player),
[Hidizs AP80 Pro-X](guide/players/hidizs-ap80-pro-x.md#update-the-library-on-your-player),
[Hidizs AP80 Pro Max](guide/players/hidizs-ap80-pro-max.md#update-the-library-on-your-player),
[Surfans F28](guide/players/surfans-f28.md#update-the-library-on-your-player),
[AiMoonsa B27](guide/players/aimoonsa-b27.md#update-the-library-on-your-player),
[AGPTEK M3](guide/players/agptek-m3.md#update-the-library-on-your-player),
[Ruizu X02](guide/players/ruizu-x02.md#update-the-library-on-your-player),
[Fosi Audio DAP Neo](guide/players/fosi-dap-neo.md#update-the-library-on-your-player),
[Sony Walkmans](guide/players/sony-walkman.md#update-the-library-on-your-player),
[Sony Walkman E390 series](guide/players/sony-walkman-e390.md#update-the-library-on-your-player),
[Cowon Plenue D2](guide/players/cowon-plenue-d2.md#update-the-library-on-your-player),
[SanDisk Clip Sport Plus](guide/players/sandisk-clip-sport-plus.md#update-the-library-on-your-player),
[SanDisk Clip Sport](guide/players/sandisk-clip-sport.md#update-the-library-on-your-player),
[SanDisk Clip Jam](guide/players/sandisk-clip-jam.md#update-the-library-on-your-player),
[Lotoo PAW 6000](guide/players/lotoo-paw-6000.md#update-the-library-on-your-player),
[Lotoo PAW GT2](guide/players/lotoo-paw-gt2.md#update-the-library-on-your-player),
[Lotoo PAW Pico](guide/players/lotoo-paw-pico.md#update-the-library-on-your-player),
[Shokz OpenSwim Pro](guide/players/shokz-openswim-pro.md#update-the-library-on-your-player),
[Victor Reader Stream 3](guide/players/humanware-victor-reader-stream-3.md#update-the-library-on-your-player),
[Mechen M30](guide/players/mechen-m30.md#update-the-library-on-your-player),
[FiiO Android players](guide/players/fiio-android.md#update-the-library-on-your-player),
[HiBy Android players](guide/players/hiby-android.md#update-the-library-on-your-player),
[Sony Android Walkmans](guide/players/sony-android.md#update-the-library-on-your-player),
[Shanling Android players](guide/players/shanling-android.md#update-the-library-on-your-player),
[iBasso Android players](guide/players/ibasso-android.md#update-the-library-on-your-player),
[Astell & Kern Android players](guide/players/astell-kern-android.md#update-the-library-on-your-player),
[Cayin Android players](guide/players/cayin-android.md#update-the-library-on-your-player),
[Innioasis G3](guide/players/innioasis-g3.md#update-the-library-on-your-player),
[other Android players](guide/players/android-other.md#update-the-library-on-your-player),
[other Rockbox players](guide/players/rockbox-other.md#update-the-database-on-your-player). For a
player you set up, they're the instructions you gave it.

If you unchecked a playlist you had imported, delete it on the player too:
removing its file from the card doesn't remove a playlist already imported.
Some players, such as the HiBy R1 on HiBy's firmware, keep imported playlists
in their own memory, so they're still listed after you swap cards.

**Import only new or changed playlists (off by
default):** off, every playlist stays in the card's playlist folder and QueueSync
never takes one out, so the Q2's Import reads them all each time. That
is the safe choice: no playlist can miss an Import. Turn it on (your Q2's
**General** tab, under **Playlists**) if Import takes too long for you. Each
sync then adds only playlists that are new, changed or renamed, or that you
checked again. QueueSync can't see
whether you ran Import on the Q2, so when playlists from an earlier sync are
still in the folder, the sync window says how many and shows a
**I imported them on the Q2** checkbox. Check it only if you ran Import since
that sync: the unchanged ones are then taken out. Leave it unchecked and they
stay, and one whose file got damaged on the card is written again. Auto-sync never checks it for you. Playlists already on the Q2 stay there either way. The sync result
tells you how many are ready to import. If you reset the Q2 or use a new
card, click **Put All Up for Import** under **Playlists** before syncing.

**Which playlists go on the card:** your own regular, smart and Genius
playlists, and Apple's music smart playlists (My Top Rated, Recently Played,
Recently Added, Top 25 Most Played…). Built-in lists that aren't songs
(Purchased, Movies, Podcasts, Voice Memos) and folders themselves are left
out. If two playlists share a name and one is in a folder, it's named after
the folder on the Q2, e.g. **Decades - 1980's Music**. Otherwise the second
one gets " (2)" and keeps it, even if the first one goes later. A playlist you
delete in Music and make again with the same name takes the old one's place.
A playlist file QueueSync didn't write is never replaced: yours gets " (2)".

---

## 7. Auto-sync

QueueSync can notice when your Q2 connects. On your Q2's **General** tab, under
**Auto-Sync**, choose **When this Q2 connects**:

- **Ask Me (Notification)** (default): a notification asks whether to sync.
  Click **Sync Now**. (Not while QueueSync's window is in front: you're already
  looking at your Q2 then.) A notification's buttons act on the player it
  names, switching to it if another is showing; if it's been unplugged, a
  note says so instead. If QueueSync is busy with the other one, **Sync Now**
  puts it in line (see below) and the other buttons say to wait. macOS asks once whether QueueSync may show
  notifications, the first time it has one to show.
- **Sync Automatically**: syncs straight away.
- **Do Nothing**: you sync by hand.

**Several players at once.** One player shows at a time. Plug in another
while one is showing (or start QueueSync with several plugged in) and it does
what its own setting says: **Sync Automatically** puts it in line, and once
QueueSync is finished with the player showing it switches to the next one and
syncs it, in the order they were plugged in; **Ask Me** posts its own
notification; **Do Nothing** leaves it greyed out in the sidebar. A sync that
stops for your review, or a player due the **Did the Firmware Update
Finish?** question, goes to the back of the line, so the players that can
sync by themselves go first; its notification says it waits for you. Once
they're done, it syncs again and stops for you with its preview open. When a sync
finishes or stops and another player is waiting, its window closes on its own
(the notification has the summary or why it stopped, and the log is kept).
A **Sync Complete**, **Sync Stopped** or **Already Up to Date** window still
open from an earlier sync closes when an automatic sync starts, for the same
player or another. **Already Up to Date** stays open if the player has another
drive to check, or an After sync script still has to run.
**Sync Now** while QueueSync is busy puts that player in line. A player
unplugged before its turn leaves the line, and clicking a player in the
sidebar never syncs it; if firmware was put on its card last time, clicking
it asks **Did the Firmware Update Finish?**, as plugging it in would, once:
after **Not Yet**, switching back to it doesn't ask again until you unplug it
and plug it in again.

Automatic syncs follow every safety rule. Like a sync you start yourself,
they remove what you no longer sync or deleted from your Mac, as Finder does.
Unless you choose otherwise under **Advanced…** (below), they **never eject**. If
anything needs your decision (the first sync with a card, a different Music library, playlists to remove because Music shows none,
not enough space, converting that would take more than about 10 minutes, or audiobooks, podcasts or photos switched on
that QueueSync has no access to), they stop with the
preview waiting in QueueSync, which says why, and notify you (see below). If QueueSync has
access but couldn't read a library this time, the rest syncs and the
notification says what was left out. A card's
first sync is done once a sync runs to the end, even if a file had a
problem; one you stop doesn't count. A first sync with nothing to do doesn't
stop, and doesn't count either: the first one that would change something
still waits for you. When an
automatic sync finishes,
a notification names the player, says what was added, updated and removed, and
has **Eject** and **Verify Files** buttons. If some items had problems, or the
sync stopped, its title says so, as the window's does. The steps for your Q2
are in the Sync Complete window, so open QueueSync to read them (**Verify Files**
closes that window; the steps are also in [section 6](#6-update-the-library-on-your-player)).
If the card has extra files (music QueueSync didn't put there), that window says how many: to review them, click **Done**, then
**Sync**. With another player waiting its turn, that window closes too; the
notification says how many there are.

### Advanced: answers chosen in advance

You can choose ahead of time what automatic syncs do without asking, for each
player on its own. What you no longer sync, or deleted from your
Mac, isn't a question:
an automatic sync removes it, as a sync you start yourself does. On the
player's **General** tab, with **When this Q2 connects** set to **Sync
Automatically**, click **Advanced…** next to **When a sync needs a
decision** (the row shows only with Sync Automatically). Each question's first answer is the one it starts on:

| Question | Answers |
|---|---|
| **Music QueueSync didn't put there** | Leave Them · Delete Them |
| **When a sync finishes** | Leave It Connected · Eject |

**Delete Them** shows a warning. Nothing changes until you click
**Done**; **Use Defaults** puts every answer back to the first one. When an
answer isn't the default, a line under **Auto-Sync** says what automatic syncs
do without asking ("Without asking, automatic syncs eject when done."), so
you can't forget it. The **Sync Complete** notification
says what was removed.

With **When a sync finishes** set to **Eject**, QueueSync ejects the player
(every drive of a player with several) once an automatic sync finishes
cleanly, or finds nothing to sync: nothing stopped for review, nothing
failed, every library could be read, and no files on the player for you to
look at. Otherwise it stays
connected, since you'll need it. The **Sync Complete** notification says it
was ejected, or why it couldn't be, with **Eject** to try again. With other
players waiting their turn, the next one starts as soon as the eject is done.

It doesn't eject straight away: it counts down for 10 seconds first, so a
player you plugged in to change a setting isn't ejected before you can stop
it. Any of these keeps it connected:

- **Stay Connected** in the notification, or in the menu bar item, which shows
  "Ejecting in … seconds" while it counts down. (**Eject Now** skips the wait.)
- **Using QueueSync** while the sync or the countdown runs: bringing it to the
  front, or clicking or typing in it. You're probably there to change
  something.
- **Pause Automatic Syncs** in the menu bar item (see below).

The notification then says the player was kept connected and why, such as
"Kept connected because you switched to QueueSync.", with **Eject** for when
you're done. If you unplug the player, eject it in Finder or change **When a
sync finishes** during the countdown, the notification only says how the sync
ended.

These answers apply only to automatic syncs (and **Sync Now** from a
notification); a sync you start yourself shows its preview, unless the
**Sync** button's menu is set to **Sync Now**. Not enough
space, a library that looks wrong, a different Music library, or a library
QueueSync has no access to always stops a sync, whatever the answers. So does
a first sync, if it's automatic.

### When QueueSync needs you

Some moments need your decision: an automatic sync stopped for review, a new
Q2 to set up, the **Did the Firmware Update Finish?** question, or a finished
sync that left extra files on the card. QueueSync handles
them all the same way, like other Mac apps, and **never takes focus from the
app you're using**:

- **QueueSync is in front:** the window shows it straight away, with no
  notification.
- **You're in another app, or the window is closed:** a notification says what
  needs you, and QueueSync's window opens *behind* your other windows (the Dock
  icon comes back), with the preview or question ready. Click the notification
  (or **Open QueueSync**) to bring it forward.
- **Notifications are off for QueueSync:** its Dock icon also bounces, so you
  still find out. When QueueSync can't carry on without you (a sync stopped for
  review, setup, the firmware question), it keeps bouncing until you click
  QueueSync; for extra files on the card, it bounces once.

An automatic sync that needs nothing from you doesn't bounce the Dock icon or
open its sheet in the background: the notification and the menu bar icon say
what's happening, and the progress or result shows when you bring QueueSync
forward.

**Tip:** so you can't miss these, set QueueSync's notifications to
**Persistent** in **System Settings › Notifications › QueueSync**. They then
stay on screen until you click or dismiss them.

For auto-sync to work, QueueSync must be running. It stays in the **menu bar**
when you close its window. To start it automatically, open **QueueSync ›
Settings › General** and turn on **Open QueueSync at login**. While auto-sync is on and
QueueSync doesn't open at login, the Q2's General tab also shows an **Open at
Login** button under **When this Q2 connects**. QueueSync doesn't ask anywhere
else.

The **menu bar item**, a sound wave like the one in the app icon (it turns into
sync arrows while a sync runs), shows whether your Q2 is connected and lets you
sync (**Review & Sync…** or **Sync Now**, as the **Sync** button's menu is set), **Eject**, **Open QueueSync**, open **Settings**, the help or the About
panel, or **Quit**. It's always shown. While QueueSync has a Dock icon, the Dock
menu (right-click the icon) has the same sync item and **Eject** too.

**Pause Automatic Syncs** in the menu bar item stops automatic syncs for every
player at once, for when you plug one in to change something on it. While
paused, a player set to **Sync Automatically** asks instead (its notification
still offers **Sync Now**), and its General tab says syncs are paused. Each
player's own setting is left alone, so **Resume Automatic Syncs** puts every
player back as it was. The pause lasts until you resume, even if QueueSync
quits. Pausing during an automatic sync keeps that player connected
afterwards.

While QueueSync's window is closed, its **Dock icon is hidden** and the app lives
only in the menu bar; **Open QueueSync** there brings the window and the Dock icon
back. The first time you close the window, QueueSync explains this and offers
**Keep in Menu Bar** or **Quit QueueSync**. Check **Don't show again** to close the
window quietly from then on; to see it again, click **Show Menu Bar Tip Again**
in **Settings › General**.

On a Mac with a notch, or with many menu bar items, the QueueSync icon can be
hidden behind the notch. Quit other menu bar apps or use a menu bar manager to
make room, or open QueueSync from the Applications folder.

---

## 8. Verify the card

microSD cards can damage files without warning. On your Q2's **General**
tab, under **Card**, click **Verify Card…** (or **Player › Verify Card…**, or
**Verify Card…** on the Sync Complete window). On a player's built-in
memory these say **Built-in Memory** and **Verify Built-in Memory…**, and on
an iPod **iPod** and **Verify iPod…**.

QueueSync reads every file it put on the card (songs, audiobooks, podcast
episodes, photos, covers and playlists) and checks that it's still exactly what
was written. For that, it keeps a fingerprint of each file it copies. Nothing
changes while it checks, and your Mac's files aren't needed.

A converted song is checked too: as the file QueueSync made, not against your
original.

- **Damaged**, **Missing** and **Can't be read** files are listed. Click **Fix
  Files** to copy, convert or make them again (this goes through the same
  checks as a sync). Converted songs come back in the same format.
- If a file can't be fixed, the list says why, for example because it's no
  longer on your Mac, or needs more free space: the damaged copy stays until
  the new one is complete. It stays on the card as it is, and the result after fixing
  says how many there are.
- If you click **Stop** after damage was found, the result says how far the
  check got. The rest wasn't checked.
- **Files changed on the card** are left alone: you, or another app, saved or
  replaced them after QueueSync did. Point at the line to see which. To get
  QueueSync's version back, delete the file and sync.
- **Files that weren't checked** are counted, with the reason. A file has no
  fingerprint if it was already on the card.
  Songs, audiobooks and podcast episodes are then compared with the files on
  your Mac; anything else can be checked once it has been copied again.
- When all is well, click **Eject** to eject the card right from the results,
  or **Done** to keep it connected.
- If files keep getting damaged, the card may be failing.
- Checking a full card over USB takes a while; a card reader is faster.

---

## 9. Eject safely

Always eject before unplugging:

- click **Eject** on the result after a sync, or
- the eject button next to your Q2 in the sidebar, or the **Eject** button on
  its page, or
- **Eject** in the menu bar item, or
- **Player › Eject** (**⌘E**), or right-click your Q2 in the sidebar, or
- **Eject** in the Dock menu (right-click QueueSync's Dock icon).

If QueueSync's window isn't in front (you ejected from the menu bar item, the
Dock menu or a notification, say), a notification tells you whether the card was ejected;
click it to open QueueSync.

On a player with built-in memory and a card, eject ejects both drives.

If the player is unplugged while QueueSync is reading it or showing **Ready to
Sync**, the sheet says so: nothing on it changed. Unplugged while copying, the
sync stops and its result says the player was disconnected; connect it and
sync again to finish.

Your Mac doesn't go to sleep by itself while QueueSync copies to the player,
though its display may turn off. Closing a laptop's lid still puts it to sleep,
so leave it open until the sync is done.

If ejecting fails, QueueSync says so and the card stays connected. Close any
Finder windows showing the card and try again.

Ejecting or plugging in a different drive (another card, a USB stick)
while a sync runs doesn't affect the Q2 being synced, and the sidebar shows
the change straight away.

---

## 10. Frequently asked questions

**Which version of QueueSync do I have?** Choose **QueueSync › About QueueSync**.
It shows the version and build, for example `Version 0.1 (142 · 0e7d893)`.
Mention it when you report a problem. The same panel links to the QueueSync
website, and so does **Help › QueueSync Website**. For a newer version, see
[New versions of QueueSync](#new-versions-of-queuesync).

**I dragged songs onto QueueSync and nothing was added. Why?**
QueueSync doesn't keep a library of its own: it copies what's in your Mac's
Music, Books, Podcasts and Photos apps. When you drop files or folders on its
window, a sheet says which app each kind belongs in: songs in Music
(**File › Import…**), audiobook files (`.m4b`) in Books (**File › Add to
Library…**), pictures in Photos (**File › Import…**), with a button to open
that app. Add them there, then choose them in QueueSync's sidebar or on your
player's page. Podcast episodes come from the Podcasts app, which can't add
your own files. Video and other files aren't synced. Nothing you drop is
copied.

**A tab says it needs another firmware. How do I get it?**
On the Shanling Q2 and HiBy R1, QueueSync installs it: see their pages. On
other players, install it yourself: **How to Get …** on the tab opens the
firmware's own page. After you install it, choose it under **Firmware** on the
player's **General** tab.

**I switched firmware. What happens to my audiobooks, podcasts and photos?**
If the new firmware can't use a kind the old one could (Q2 Pod's audiobooks,
podcasts and photos after a switch to Shanling's stock firmware, or Sonix's
podcasts after a switch to HiBy's), QueueSync stops syncing it
and leaves what's already on the card where it is. QueueSync never deletes
it. That kind's tab on your player's page says how much is left and in which
folder, for example "The card still has 11.1 GB of audiobooks from Q2 Pod in
the Audiobooks folder", with **Show in Finder**. To get the space back, delete those folders in Finder
and empty the Trash while the card is still connected. To switch back later,
keep them; if you deleted them, the next sync after switching back simply
copies them again. Only files QueueSync copied are counted.

**How do I report a problem?** Choose **Help › Report a Problem…**, which
opens the website's Support page. There you can report on GitHub (you need a
free account) or send an email. Say which versions of macOS, QueueSync and
firmware you have, what you synced and what happened. If it happened during a
sync, add the log (**Help › Show Sync Logs**), after removing anything
personal. On GitHub, choose **Bug report**, or **Feature request** for an idea.

**How do I say how my player works with QueueSync?** Click **Send a Player
Report…** on your player's **General** tab, or choose it from the **Help**
menu. It opens a page on the website where you can report on GitHub or send
an email. "Everything works" is just as useful as a problem: most players in
the list haven't been checked on a real one yet.

**Why can't this audiobook be synced?**
It's protected (DRM), or its files can't be read. (A book that isn't
downloaded doesn't appear at all: download it in Apple Books.) Hover over
the reason on the **Audiobooks** tab. Most audiobooks from the Apple Books
store are protected and only play in Apple's apps; a DRM-free copy you add to
Apple Books (**File › Add to Library**) syncs.

**I played an episode on the Q2. Why is it still unplayed on my Mac?**
QueueSync only reads the Podcasts app: Apple doesn't offer a way for other
apps to change it, and its library syncs with your iPhone through iCloud, so
writing to it could cause trouble. Mark the episode played on your Mac or
iPhone instead. With Apple's default setting (**Remove Played Downloads**),
the Podcasts app removes the download within about a day, and the next sync
removes the episode from the card. With an
**unplayed** or **new** rule, a played episode is removed at the next sync
straight away, unless you chose it by hand. Q2 Pod remembers your place in
an episode only after its first 30 seconds and before its last 30.

**Why can't this podcast episode be synced?**
It's a video episode (video podcasts aren't synced) or it's protected,
like some episodes from paid subscriptions. An episode that isn't downloaded
doesn't appear at all: download it in the Podcasts app.

**Can QueueSync change my Apple Books library?**
No. It only reads Apple Books' folder, with a read-only permission you give
once.

**Can QueueSync change my Photos library?**
No. It only reads it, with the permission macOS asks for the first time.
Photos are copied as new JPEGs sized for the Q2's screen, without location
data; your originals aren't touched.

**Why does an album stop at 500 photos on the Q2?**
Q2 Pod shows at most 500 photos in an album and in All Photos, and at most
200 albums. QueueSync still copies everything, and the sync preview warns you.
Split a big album into smaller ones in Photos to see them all.

**Photos or Cover Flow don't build on the Q2.**
Both need at least 16 MB free on the card.

**Can QueueSync damage my Apple Music library?**
No. It only reads your library, and macOS itself prevents it from writing to
your Music folder. It still makes sense to keep a backup of your Mac, as with
any app.

**Does the Music app need to be open?**
No. QueueSync reads your library through a macOS service that starts by itself
when it's needed. Music you add or change shows up after **Refresh Music**,
or at your next sync.

**Why is a cover missing in Song Info when Music shows it?**
This is a bug in Apple's Music app: it can stop giving other apps a song's
cover, though it still shows the cover itself. We've seen it after many covers
and tags were edited. An album's cover can be missing on the player for the
same reason.

To bring the covers back:
1. In Music, put the songs with missing covers in a new playlist.
2. Open the playlist, choose **View › as Playlist**, and scroll slowly to the
   end, so that every cover shows.
3. In QueueSync, click **Refresh Music**.
4. Delete the playlist. Your songs stay in Music.

For just one song, play it for a few seconds instead of making a playlist.

**It says "QueueSync can't read your Music library, so nothing was synced".**
Music is turned on for the player, but QueueSync isn't allowed to read your
library on this Mac yet, as after importing your selections from Q2 Sync.
Nothing on the card changed. Click **Allow Access to Music…** on the player's
**Music** tab, then sync again.

**It says "QueueSync is still waiting for the Music library".**
If macOS is asking whether QueueSync may use your Music library, QueueSync can't
read it until you answer. Look for that question, which may be behind another
window, and click **Allow**: your library then loads by itself.
If macOS isn't asking, open the Music app, or restart your Mac.

**It says "The Music library isn't responding".**
Reading your library normally takes a few seconds, and the bottom of the
sidebar shows a small ring and counts the songs as it goes ("2,000 of 10,711
songs"), as do the middle of the window and the sync sheet, with a larger ring.
If it takes longer, QueueSync waits as long as the count keeps moving. If nothing
moves for 30 seconds, QueueSync stops waiting and says so, and nothing is synced.
Click **Try Again** (at the bottom of the sidebar). If it keeps happening, open
the Music app, or restart your Mac. If **Try Again** keeps failing, quit and reopen QueueSync: a read that
has stopped answering can't be stopped, so **Try Again** waits for that same
read.

**It says "Music shows no playlists".**
QueueSync read your library and found no playlists at all, so the sync would
take the ones it put there off your player, or songs you chose through them.
If you deleted all your playlists, click **Sync**. If you didn't, the read went
wrong: click **Cancel** and sync again. Sync Now and automatic syncs always stop
for this.

**It says "Most songs on the card aren't in the current Music library".**
More than half of the songs QueueSync put on your player, and at least 25,
aren't in the library Music has open now: you opened another library, this is
another Mac, or you rebuilt your library. Click **Sync and Remove** to make the
player match the current library: the old songs go, and the ones you chose now
are copied. Or click **Cancel**, and nothing changes. Music you copied onto the
card yourself isn't part of this. Sync Now and automatic syncs always stop for
it. Unchecked songs still count as being in your library.

**Why are some songs "can't be synced"?**
They're either protected by DRM or only in iCloud (not downloaded to your Mac),
or, on a player you set up, in an audio format you didn't choose for it
("Can't play on Walkman: ALAC").

- **Apple Music subscription songs** are always protected, even when you've
  downloaded them for offline listening, so they can never be copied to a Q2
  (or any other non-Apple player). The same goes for iTunes Store purchases
  from before 2009 that were never upgraded to iTunes Plus.
- **Your own music that's only in iCloud** (uploaded or matched through
  iTunes Match or Sync Library) can be synced once it's on your Mac: download
  it in Music first. QueueSync never downloads songs itself.

**What does "Too big for this card" mean?**
Your card is formatted FAT32, which can't hold a file of 4 GB or more. Such a
song, audiobook or podcast episode is listed under **Can't Sync** and isn't
copied; everything else syncs. A good copy already on your player stays there. A
song that's converted on the way is judged by its size after converting. exFAT
cards don't have this limit. The reason shows only while the card is connected.
It isn't the same as **Too big to play**, which is about what the player can
play: such a book is still copied.

**What does "Empty file" mean?**
The file is on your Mac but has nothing in it (0 bytes), which can happen when a
disk is failing or a copy was cut off. QueueSync never copies an empty song,
audiobook or podcast episode. It's listed under **Can't Sync**, and a good copy
already on your player stays there. Replace the file or download it again, and
the next sync treats it like any other. If you see several, check the disk and
your backup.

**Why does my player list some songs under "Unknown Artist"?**
The player reads the title, artist and album from the tags inside each
song file, and QueueSync copies song files exactly as they are. Music can
show everything right even when a file's own tags are laid out in a way
your player doesn't fully read. This happens with some old MP3s, usually
old iTunes rips: the song shows under **Unknown Artist**, its file name
shows instead of its title, or it lands in an album called **Songs**.

To fix it, rewrite the tags in Music: select the songs and choose
**File › Convert › Convert ID3 Tags…**, then **v2.3**.
Converting songs that already have newer tags does no harm, so you can
select all your MP3s. The next sync copies the rewritten songs again; then
update the library on your player (on a Q2, **Update Library › Scan music
now**). If a song still shows wrong, its tag may hold a broken (empty)
entry that converting keeps. Convert that song to **None**, then to
**v2.3**, and sync again. This can drop the song's album cover: if it's
gone, paste the cover back in the song's **Get Info › Artwork** before
syncing. The Shanling Q2 on Q2 Pod does this; see
[its page](guide/players/shanling-q2.md#songs-under-unknown-artist).

**Does QueueSync work with an Apple Music subscription?**
Only for the music files you own. Your subscription doesn't stop QueueSync from
syncing your local, DRM-free files, but songs added from the Apple Music
catalog can't be copied. To get a song onto your Q2, buy it (the iTunes
Store sells DRM-free files) or add your own copy to the Music app.

**I unchecked an album but it's still on my Q2.**
Click **Apply** on the tab, then sync: the next sync removes it, as Finder
does. **Ready to Sync** lists what goes before anything is removed; **Sync Now**
and automatic syncs remove it without stopping there.

**I deleted a song in Apple Music. What happens to the copy on the card?**
The next sync removes it, as it does with audiobooks, podcast episodes and
photos deleted from your Mac. **Ready to Sync** lists it under **Remove Songs**
with the reason **No longer in Music**. To keep it, copy it off the card in
Finder first. A song that's only in iCloud, or whose file is missing, is still
in Music, so it stays on the card.

**What happens to music I copied onto the card myself?**
It's left alone unless you choose otherwise under **On Card Only**. QueueSync
never overwrites it. If you copy a file to the card while a sync is open and it
takes a name the sync was about to use, the result says so and your file stays;
sync again to copy the one it held up.

**My new music doesn't show on the Q2.**
Run **Update Library** on the Q2 (see section 6).

**The card is full.**
The capacity bar warns you: red **Over** shows how much doesn't fit.
Uncheck about that much music. What you've unchecked is already counted as
free, since a sync removes it before copying.
An update can need more room for a while, as the old copy stays until the new
one is complete. If there isn't enough, **Ready to Sync** says so before
anything is copied, though the capacity bar shows that it fits afterwards.
QueueSync always leaves 200 MB free for the Q2's own use: the bar's striped
**Reserved** part, which turns red where your selection reaches into it.

**How do I start over with my card?**
You usually don't need to: uncheck what you don't want, and the next sync
removes it. To clear the card anyway, there are two ways:

- **Format it,** for a completely fresh start. Follow **Card format** on your
  player's own page, under **Players**, and read what formatting removes
  first: on some players that includes the firmware, and a few, such as an
  iPod, shouldn't be formatted in Disk Utility at all. QueueSync then sees a
  new card, so you set it up and choose what to sync again.
- **Delete the music, audiobook, podcast and photo folders in Finder,** then
  empty the Trash while the card is connected, or the space isn't freed.
  Anything you put in those folders yourself goes too. QueueSync still knows
  the card, so your choices stay, and the next sync copies everything you've
  chosen again.

**QueueSync says it couldn't read my card.**
Your Mac wouldn't let QueueSync read its record of the card, or a folder it
syncs to. The sync stopped before changing anything, as the card would
otherwise look empty. Eject the card, connect it again and sync once more.

**QueueSync says its record of this card is damaged.**
This should be very rare. QueueSync stops before changing anything, and you can
have it start a new record:

1. Open the card in Finder and press **⇧⌘.** (Shift-Command-period) to show
   hidden files.
2. Open the `.queuesync` folder and move `manifest.json` to the Trash. Leave the music and other folders as they are.
3. Press **⇧⌘.** again to hide those files, then sync.

Songs copied as they are and audiobooks are recognized, not copied again.
Photos, playlists, converted songs and songs with a cover added inside can be
copied a second time, with " (2)" in the name. QueueSync won't remove the older
photos and playlists; you can delete them in Finder.

**QueueSync says my card was set up by Q2 Sync.**
It needs to be erased and synced fresh, once: see
[Coming from Q2 Sync](#coming-from-q2-sync).

**What are the `.queuesync` and `_explaylist_data` folders on the card?**
`.queuesync` holds QueueSync's record of what it copied. Please don't edit `manifest.json` in it, the record itself.
`_explaylist_data` holds playlists for the player to import. On Q2 Pod you'll also see
`Audiobooks`, `Podcasts` and `Photos` (one folder per book, show or album),
and Q2 Pod's own hidden folders, such as `.photos` and `.coverflow`, which
QueueSync leaves alone.

**Can I rename my card?**
Yes. In Finder, Control-click the card in the sidebar, choose **Rename**, type
the new name and press Return. QueueSync recognizes the card by its unique ID, not
its name. Renaming doesn't erase anything; erasing the card in Disk Utility
does, and QueueSync then sees it as a new card. To change only the name
QueueSync shows, see [Naming your players](#naming-your-players).

**Can I use the same card with another Mac?**
It's best to sync a card from one Mac. Each sync makes the card match that
Mac's choices, so it can remove what another Mac put there: also audiobooks,
podcasts or photos, if that type is off on this Mac. With separate
Music libraries, songs can end up on the card twice.

The first time a Mac syncs a card another Mac synced, it stops at the preview, so
you can see what would go. Later syncs don't stop for a type that's off.

**Where are the logs?**
Choose **Help › Show Sync Logs**, or click **Show Logs in Finder** under
**Card** on your Q2's **General** tab. When a file couldn't be copied, moved
or deleted, its **ERROR** line ends with codes in square brackets, such as
`EPERM: Operation not permitted`. They say why, so keep them when you report
a problem.

**I clicked "Ignore This Drive" by mistake.**
**QueueSync › Settings › General › Ask Again About Ignored Drives**.

---

## 11. Keyboard shortcuts

| Shortcut | What it does |
| --- | --- |
| **⌘0** | Open the QueueSync window |
| **⌘1** to **⌘4** | Show Artists, Albums, Genres or Playlists |
| **⌘5** | Show your Q2 (with no player connected, Connect Your Player) |
| **⌘6** | Show Audiobooks: the Books browser (when the sidebar has an Audiobooks section) |
| **⌘7** | Show Podcasts: the Episodes browser (when the sidebar has a Podcasts section) |
| **⌘8** | Show Photos: the Albums browser (when the sidebar has a Photos section) |
| **⌘R** | Refresh what the sidebar shows: the Music library, or Audiobooks, Podcasts or Photos in their browsers and on the player's tabs of the same name (dimmed on the Connect page, when nothing is turned on, on a player's General tab with Music off or a tab that only says which firmware you need, and until you've allowed access to that library) |
| **⇧⌘R** | Show the selected songs, books or episodes in Finder |
| **⌘F** | Search your library or the lists on your Q2's page, or filter the sync preview |
| **⌘**-click a checkbox | On the Music, Audiobooks, Podcasts and Photos tabs, check or uncheck every item shown |
| **⌘I** | Show or hide Song Info, Book Info on Books, Episode Info on Episodes, or Photo Info on Albums |
| **⇧⌘S** | Review & Sync… or Sync Now, as the **Sync** button's menu is set |
| **⌘E** | Eject |
| **⌘,** | Settings |
| **⌘?** | This guide |
| **⌘Q** | Quit QueueSync |

---

## Coming from Q2 Sync

QueueSync replaces Q2 Sync. A card from Q2 Sync needs a fresh start, once:
QueueSync keeps a more detailed record of what's on your card, so it can check
every file for damage later, and a card from Q2 Sync doesn't have that. Until
the card has been erased, QueueSync doesn't sync or change it, and says **This
card was set up by Q2 Sync**. You don't have to choose everything again.

1. **Copy anything you put on the card yourself to your Mac.** Erasing removes
   everything. On Q2 Pod that includes its own data, such as ratings and EQ
   presets: in Q2 Sync, click **Back Up Now** on your Q2's **General** tab. You
   can put it back later, with **Restore…** in QueueSync: choose the backup in
   **Downloads › Q2 Sync Backups** (see
   [Back up Q2 Pod's data](guide/players/shanling-q2.md#back-up-q2-pods-data)).
2. **Erase the card.** Put the card in a card reader first: some players
   can't read a card that was erased through their cable. The steps are under
   [Card format](guide/players/shanling-q2.md#card-format) on the Q2's page.
   Deleting the files in Finder isn't enough: Q2 Sync's hidden folder stays on
   the card.
3. **Set up your Q2 in QueueSync,** and click **Import My Selections from Q2
   Sync…** in the setup window. The music, audiobooks, podcasts and photos you
   had selected are selected again.
4. **Sync.** Everything is copied, so this can take a few hours.
5. **Delete Q2 Sync,** so the two don't both sync your card.

Not ready yet? Q2 Sync keeps working with your card until you erase it.
