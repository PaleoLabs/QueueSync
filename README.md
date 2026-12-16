<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.png">
    <img src="docs/images/logo-light.png" alt="QueueSync" width="360">
  </picture>
</p>

<p align="center">
  <b>Sync the music, audiobooks, podcasts and photos on your Mac to your music player, the way Finder syncs an iPod.</b>
</p>

<p align="center">
  Your own files, not Apple Music subscription songs · Shanling Q2, HiBy R1, iPods and other Rockbox players, and players you describe yourself
</p>

<p align="center">
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-0A54DB?logo=apple&logoColor=white">
  <img alt="Swift 6.2" src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-0A84FF">
</p>

> [!IMPORTANT]
> **QueueSync copies your own files, not copy-protected ones.**
>
> **It syncs** what's on your Mac, from the apps you already use:
> - **Music:** songs stored as **local, DRM-free files** in the Music app,
>   such as music you've ripped from CDs, bought from the iTunes Store
>   (DRM-free since 2009), downloaded from Bandcamp or elsewhere, or added
>   yourself, in MP3, AAC, Apple Lossless (ALAC), WAV and AIFF.
> - **Audiobooks** you added to Apple Books yourself, such as `.m4b` files.
> - **Podcast episodes** the Podcasts app has downloaded.
> - **Photos** from your Photos library.
>
> Audiobooks, podcasts and photos need a player and firmware that hold
> them; the [compatibility table](#firmware-compatibility) says which.
>
> **It can't sync:**
> - **Apple Music subscription songs**, even ones downloaded for offline
>   listening: Apple protects them with DRM so they only play in Apple's
>   apps. Songs that are only in iCloud (not downloaded to your Mac) are
>   skipped too.
> - **Audiobooks bought in Apple Books**, which are almost all protected,
>   and **some paid podcast episodes**, from subscriptions.
> - **Video**, from any app.
>
> QueueSync lists everything it can't copy under "can't be synced", so you
> always know what's left out. It never imports files: to add something,
> add it to Music, Books, Podcasts or Photos first.
>
> **Players:** checked on a **Shanling Q2**, a **HiBy R1** on HiBy's
> firmware and on Sonix, and an **iPod 5.5G** running Rockbox. The other players QueueSync knows are
> defined from their documentation and users' reports, not yet checked on a
> player ([Requirements](#requirements) and the
> [compatibility table](#firmware-compatibility) say which). Any other player
> that shows up on your Mac as a drive can be described in a few short pages.
> **Android-based players:** take out the memory card and sync it in a card
> reader; syncing over the USB cable isn't supported yet. QueueSync knows
> FiiO's, HiBy's, Sony's, Shanling's, iBasso's, Astell & Kern's and Cayin's players and Innioasis's G3, and has an "Other Android player" entry for the rest.

---

Remember plugging in an iPod? It showed up in the sidebar, you ticked the
music you wanted, clicked **Sync**, and that was it. Everything just stayed
up to date.

The Shanling Q2 is a wonderful little player, but on a Mac it's just a drive.
No sidebar, no sync, no playlists. **QueueSync brings that iPod experience back** for
the music collection you keep in the Music app. Your Q2 appears in its own
window the moment you plug it in, or when you open QueueSync with it plugged in. Choose your artists, albums, genres and
playlists, preview exactly what will change, and
click Sync. Next time, only what's new is copied.

Plenty of us still keep a carefully built library in the Music app, the one
place that syncs to an iPhone, an iPod, and everything else. Moving to
another player shouldn't mean giving that up. QueueSync treats your Music
library as the source of truth and keeps your Q2 matching it, so the Q2
simply becomes one more device your library syncs to.

It's a native Mac app built with SwiftUI, and it's built to feel like part of
macOS: a sidebar and detail layout, SF Symbols, a menu bar item, notifications,
and light and dark mode.

## Highlights

### 🎵 Pick your music, the familiar way
Sync your **entire library** of local music files, or tick exactly the **artists, albums, genres and
playlists** you want. Add a new album by an artist you've ticked, and it
syncs on its own. **⌘**-click a checkbox to tick or untick a whole list, and
click a column header to sort it. Clear a song's checkbox in Music and it stays
off your player (**Sync only checked songs**). As in
Finder, your changes wait for **Apply** (or **Revert**), and you can untick
**Sync music** to sync only audiobooks.

### 📚 Audiobooks from Apple Books
On Q2 Pod, sync **all your audiobooks or just the authors and books you
tick** from Apple Books, like Finder does for an iPod (a ticked author's new
books come too). Each book gets its own folder in
`Audiobooks`, where Q2 Pod remembers your place and shows chapters. Protected
(DRM) books are listed but can't be ticked. Browse them in the sidebar's
**Audiobooks › Books** section, by author like the Music browser, which
shows each book's length, size and whether it's on your Q2, with search and
**Book Info** (**⌘I**). If Apple Books has a book's name wrong, **Settings ›
General** can use the title and author in the book's file instead. Needs Q2 Pod
1.3.0 or later.

### 🎙️ Podcasts from the Podcasts app
On Q2 Pod, sync the episodes the **Podcasts** app has downloaded, like Finder:
**Automatically copy** [**3 most recent** / **all unplayed** / …] **episodes
of** [**all podcasts** / **selected podcasts**], with a **Shows** | **Episodes**
bar to tick shows and single episodes by hand. Episodes
go in `Podcasts/<show>`, where Q2 Pod lists them under Library › Podcasts and
remembers your place (on the Innioasis Y1 and Y2, in `Audiobooks/<show>`,
the only folder where they keep your place). QueueSync only reads the Podcasts app, and leaves episodes
the q2-podcasts card app downloaded alone. Browse them in the sidebar's
**Podcasts › Episodes** section, shows on the left and their episodes on the
right, with **Episode Info** (**⌘I**). Needs Q2 Pod
1.3.0 or later.

### 🖼️ Photos from your Photos library
On Q2 Pod, sync **all photos and albums or just the albums you tick**, like
Finder does for an iPod (the albums listed in the same order as the Photos
browser, under **Media Types** and **My Albums** headings), with **Only
favorites** and recent photos. Each album becomes a folder in `Photos`,
copied as JPEGs sized for the Q2's screen without location data. QueueSync
only reads your library. Browse it in the sidebar's **Photos › Albums**
section, albums on the left and their photos on the right like the Music
browser, with **Photo Info** (**⌘I**). Needs Q2 Pod 1.3.0 or later. Photos
also sync to the Innioasis Y1, Y2 and G3, the Sony Walkman E390 series, and
Rockbox players with a colour screen (iPod 5th generation and classic,
SanDisk Clip Zip, HiFi Walker H2 / Surfans F20), sized for each screen.

### 🔎 Browse your library against your Q2
The **Music Library** browser marks what's on your Q2, what the next sync adds
and what can't be copied, even with the Q2 unplugged. Search it by artist,
album, genre, playlist or song (**⌘F**), and sort any list by its columns,
so what's on your player or coming next sync is grouped together. Double-click a song or press **⌘I** to
open or close **Song Info**: its artwork, tags, file details and plays, with
**Show in Finder**.
With several players, the browsers follow one: the one plugged in, or the one
you pick from the player button in the browsers' toolbar when none is. The sidebar shows only what's
turned on for it. **View › Reset Window Size** puts the window back to its
starting size, centered on the screen.

### 👀 See every change before it happens
The **Ready to Sync** preview lists every song, audiobook, podcast episode and photo that will be
added, updated, renamed or removed, which songs are converted on the way, and how much space is left afterwards.
Nothing changes until you click **Sync** on it, and nothing is removed unless
you tick **Remove Them** (the button then reads **Sync and Remove**).

### ⚡️ Fast, incremental syncs
Only new or changed songs are copied. Retag a song in Apple Music and it's
renamed on the card instead of copied again. A **time remaining** estimate
keeps you posted.

### 📋 Playlists that actually make it
Regular playlists, smart playlists and Genius playlists are written for the
Q2's **Library → Playlists → Import**. By default every playlist stays in the
import folder, so none can miss an Import. If Import is slow for you, turn on
**Only put new or changed playlists in the import folder**: the sync window
then asks whether you imported the last batch before taking any out.

### 📊 A capacity bar you'll recognize
Music, files not from QueueSync, what this sync adds, and free space, all at a
glance. When your selection won't fit, a red **Over** part shows how much
is too much.

### 🔌 Plug in and forget
**Auto-sync** when your Q2 connects (or ask first; several players plugged in at once sync one after another, and a player that needs you waits while the others sync), answers chosen in advance per player so an automatic sync doesn't stop to ask, and can eject the player when it's done after a short countdown you can stop, saying why if it stays connected (**Advanced…**), **Pause Automatic Syncs** for every player from the menu bar, notifications when it's
done (with Eject and Verify Songs) or needs your decision (without stealing
focus from the app you're in) and when you eject with the window out of
sight, a menu bar item (the Dock icon hides while the window is
closed), **Sync Now** and **Eject** in the Dock menu, and an option to open at
login (in Settings, and suggested when you turn on auto-sync). **Your own
scripts** can run before or after a sync (Settings › Scripts).

### 👋 Easy to start
A short welcome says what QueueSync does and how it works (**Help › Welcome to QueueSync** shows it again), and three one-time tips point out where to choose what to sync, the browsers' **On …** column and the button that switches players (**Help › Show Tips Again** brings them back). The main window then asks which player you have and walks you through connecting
it (for the Q2, USB Storage mode); one button opens a list of players grouped
by maker under an **Add a New Player** heading, below the players you've set up, with a search field and the players the connected drive looks like at the top, so yours is quick to find however many there are; the firmware starts on the maker's own (or Rockbox, when the player says so), so one click continues; and music you already copied to the card
by hand is recognized instead of copied twice. Another player? Describe it
once in a few short pages (name, features, the audio formats it plays,
folders, where playlists go and how their song paths are written, screen), starting blank or from a copy of a player
QueueSync knows, and it syncs like any other. Songs, audiobooks and podcast
episodes in a format it doesn't play (Apple Lossless on many low-cost
players, say) are skipped and listed as "Can't play on {player}: ALAC", or, like
Finder, converted on the way: turn on **Convert songs the {player} can't play**
on its General tab. Songs can become AAC, MP3, Apple Lossless, FLAC or WAV,
whichever the player plays; on a player that plays MP3 but not AAC, MP3 is
the first choice. **Convert higher bit rate songs** makes smaller AAC or MP3
copies of lossless songs, so more music fits. On a player whose maker says it plays only up to, say, 16-bit 48 kHz, a 24-bit 96 kHz album counts as unplayable and is converted within those limits. Your files on the Mac are never changed. Start one from **Device › New Custom Player…**: a few short pages of gray boxes, like a player's General tab, that start from scratch or copy a player QueueSync knows; edit or delete it later in **Settings › Players › Custom Players** (**Device › Edit Players…**), where **Export…** saves your players to a file, to back them up or to send one in so QueueSync supports it for everyone, and **Import…** brings them back. Sold a player? Forget it in **Settings › Players › Your Players** (a connected one from its page; both drives of a player with built-in memory and a card go together), and a new card is no longer offered as that player. Drop songs or pictures on the window by habit, and QueueSync says which app to add them to first: it syncs from your Apple apps and never imports files.

### 🖼️ Covers
A `cover.jpg` in each album folder (on by default), made from Apple Music's
artwork, so the Q2 shows covers even for songs without embedded art. On Q2
Pod, audiobook and podcast folders get one too: from the picture in the
audiobook's file, and from the show's artwork the Podcasts app already has
on your Mac. Turn it off and they're removed again. Your own cover files are
never touched. A player that shows only the art inside songs (the Innioasis
Y1 and Y2) gets the album's cover inside the copy of each AAC, MP3 or FLAC
song that has none of its own instead; so do the Snowsky Echo Mini and Echo.
Songs converted on the way keep the lyrics inside them, and their sort names,
grouping, comments, work and movement, ReplayGain and MusicBrainz IDs.

### 🛠️ Firmware, handled
Install, update or switch between **[Q2 Pod](https://github.com/DiamondBond/q2-pod)**
custom firmware and Shanling's stock firmware. QueueSync downloads the latest
Q2 Pod from GitHub (and checks GitHub's checksum); for stock, you download
Shanling's file and choose it. Either way QueueSync checks that it's genuine Q2
firmware, copies it to the card and walks you through the update on the Q2.
It keeps a copy of the stock firmware on your Mac, and when you install Q2
Pod it offers to save one first, so you can always go back. On the **HiBy R1**
it does the same for **[Sonix](https://github.com/Tartarus6/sonix-player)** and
HiBy's stock 1.6, which HiBy doesn't offer for download: QueueSync downloads it
from a community copy in one click and accepts it only when its checksum is the
known one.
After a switch, if the new firmware can't use the audiobooks, podcasts or
photos the old one synced, QueueSync says how much is still on the card and
where, so you can delete them in Finder or keep them for switching back.

### 🧰 Card tools
**Verify Card** compares every song with your Mac's copy, byte for byte, and
re-copies anything damaged. **Back up and restore Q2 Pod's data** (ratings,
unsent scrobbles, EQ presets, radio favorites and settings). *Backup and
restore are covered by unit tests but haven't been tested on a real Q2 yet, so
treat them as experimental and report anything odd.* Music that's only
on the card is never removed without asking: keep it, move it back to
your Mac, or delete it.

## Safe by design

QueueSync was built so that the worst thing that can go wrong is a bad sync to
the card, which you fix by syncing again.

- **Read-only toward Apple Music.** The library is read with Apple's
  `iTunesLibrary` framework, which can't change it. The App Sandbox gives the
  app **read-only** access to `~/Music`, so macOS itself blocks any write
  there. (A script you add yourself runs outside that sandbox, and can change
  whatever you let it; macOS asks first, in QueueSync's name, before it uses
  the player.) Song files are opened read-only. Apple Books' folder and the
  Podcasts app's folder, which you allow once to sync audiobooks and
  podcasts, are also read-only.
- **Photos is only read.** macOS only offers apps read-and-write access to
  the Photos library, but QueueSync only reads it: it never asks Photos to
  change, add or delete anything.
- **One path guard.** Every change on the card passes a single checker that
  refuses anything outside the confirmed card, on the wrong or an internal
  disk, inside your Music folder, or on the list of firmware files. It has
  two narrow exceptions, each used only when you ask: the player's firmware
  file at the card root (`update.tar`, `r1.upt`: Install Firmware), and the fixed list of Q2 Pod's data files
  (Restore Q2 Pod Data).
- **Your card is recognized by its unique ID**, which you confirm once, so
  another drive is never mistaken for it.
- **"Mac looks empty" guard.** If the library can't be read or your music drive
  is disconnected, the sync stops before touching the card. Apple Books and
  the Podcasts app have the same kind of check, and so does Photos: if one
  can't be trusted, its audiobooks, episodes or photos on the card are left
  as they are.
- **Your Mac stays awake while it copies**, so a long sync isn't cut off (closing
  a laptop's lid still puts it to sleep).
- **Your files on the card aren't replaced.** A name is checked when the sync
  is planned and again just before each song, book, episode or photo is copied.
- **A card that can't be read isn't taken for an empty one.** If QueueSync's
  record or a folder it syncs to can't be read, the sync stops.
- **Firmware only when you ask.** Firmware is downloaded only when you click
  Install or Update, and checked before and after it's
  copied to the card.
  QueueSync never flashes the Q2 itself: the Q2's own updater does that when
  you choose **TF card update**.
- **Nothing is removed without asking.** Removals are off by default, and
  removing more than 20% needs extra confirmation. Music that's only on the
  card can be moved to your Mac before it leaves the card.
- **Private.** The only network access is for
  firmware (checking GitHub for new releases of the firmware your
  players run, such as Q2 Pod, and the downloads you start), and once a day for the signed list of players, so
  new players arrive without a new version (you can turn it off in
  Settings). Nothing about you or your library is ever sent anywhere.
- **Keep a backup of your Mac.** QueueSync can back up Q2 Pod's data on the
  card, but it doesn't back up your Mac: please use Time Machine or another
  backup, as always.

## Requirements

- A Mac with Apple silicon, running macOS 15 (Sequoia) or later
- Xcode 27.2 or later (to build)
- A Shanling Q2 with a microSD card formatted **exFAT** or **FAT32** as one
  volume on a Master Boot Record partition table, set to
  **USB Storage** in its quick-access menu (or the card in a card reader)
- Or a HiBy R1 on HiBy firmware **1.2 or later** (*System › USB working
  mode › Device*) or on Sonix, with an **exFAT** or **FAT32** card. If
  your Mac doesn't see it, restart the R1. Podcasts need Sonix.
- Or a SanDisk Sansa Clip+ or Clip Zip running **Rockbox**, with its
  built-in memory and a **FAT32** card both synced (defined from Rockbox's
  source; not yet checked on a player).
- Or an iPod 5th generation (Video, 5G or 5.5G) running **Rockbox**,
  formatted for Windows (checked on a 5.5G). RockWheel, built on Rockbox,
  works too; its Help page says what differs.
- Or an iPod classic (6th or 7th generation, flash mods too) or iPod mini
  (1st or 2nd generation) running **Rockbox**, formatted for Windows
  (defined from Rockbox's source; the mini checked on a flash-modded one,
  the classic not yet checked on a player).
- Or a HiFi Walker H2 or Surfans F20 (or AIGO Eros Q, Eros K, AGPTek H3)
  running **Rockbox**, with a **FAT32** card (defined from Rockbox's
  source; not yet checked on a player).
- Or an Innioasis Y1 on its own firmware: music (MP3, AAC, FLAC), audiobooks
  and covers inside the songs, chosen by hand in the setup window (defined from Innioasis's
  documentation; not yet checked on a player).
- Or an Innioasis Y2 on its own firmware: music (MP3, AAC, FLAC), audiobooks
  and covers inside the songs, on its built-in memory and its card, chosen by hand in the setup window (defined from the
  Y1's firmware and users' reports; not yet checked on a player).
- Or a Snowsky Echo Mini, Echo or Disc on its own firmware: music (MP3,
  AAC, WAV, and FLAC on the Echo Mini and Echo) and covers on its card only, chosen by hand in the setup window (defined
  from FiiO's firmware notes and users' reports; not yet checked on a
  player).
- Or a Fosi Audio DAP Neo on its own firmware: music (MP3, AAC, FLAC, WAV)
  and covers inside the songs, on a **FAT32** card, chosen by hand in the
  setup window (defined from Fosi's support page and firmware notes; not
  yet checked on a player).
- Or a Sony Walkman from before Android (NW-A30, A40 and A50 series,
  NW-ZX300, NW-WM1A and WM1Z) on Sony's own firmware: music (MP3, AAC,
  ALAC, FLAC, WAV, AIFF), covers inside the songs and playlists (`.m3u` in
  `MUSIC`, untested), on its built-in memory and its card, chosen by hand
  in the setup window (defined from Sony's Help Guides and owners'
  reports; not yet checked on a player).
- Or a Sony Walkman of the E390 series (NW-E393, E394, E395, E393L,
  E394L) on Sony's own firmware: music (MP3, AAC, WAV, at most 44.1 kHz)
  and covers inside the songs, on its built-in memory, chosen by hand in
  the setup window (defined from Sony's Help Guides; not yet checked on a
  player).
- Or a Cowon Plenue D2 on Cowon's own firmware: music (MP3, AAC, ALAC,
  FLAC, WAV, AIFF; AAC untested) and covers inside the songs (untested), on its built-in memory and its
  **FAT32** card, chosen by hand in the setup window (defined from Cowon's
  manual and owners' reports; not yet checked on a player).
- Or a SanDisk Clip Sport Plus, Clip Sport or Clip Jam on SanDisk's own
  firmware: music (MP3 and AAC; FLAC and WAV on the Sport Plus, FLAC on
  the Sport), covers inside the songs (not on the Jam), audiobooks (Sport
  Plus) and podcasts, on the built-in memory and,
  on the Sport and Jam, a **FAT32** card, chosen by hand in the setup
  window (defined from SanDisk's manuals and owners' reports; not yet
  checked on a player).
- Or a Lotoo PAW 6000, PAW GT2 (also the Gold Touch, Gold Touch Titanium
  and Mjolnir) or PAW Pico on Lotoo's own firmware: music (MP3, AAC, FLAC
  and WAV; also ALAC and AIFF on the Pico) and covers inside the songs (not
  on the Pico, which has no screen), on the card (6000 and GT2) or the
  Pico's **PAWPICO** memory, chosen by hand in the setup window (defined
  from Lotoo's manuals and reviews; not yet checked on a player).
- Or Shokz OpenSwim Pro swimming headphones on Shokz's own firmware: music
  (MP3, AAC, FLAC and WAV), audiobooks and podcasts on its **SWIM PRO**
  memory, chosen by hand in the setup window (defined from Shokz's manual
  and guides; not yet checked on a player).
- Or a HumanWare Victor Reader Stream 3 talking book player on HumanWare's
  own firmware: music (MP3, AAC, FLAC and WAV), playlists, audiobooks and
  podcasts on its **SD card in a card reader** (it uses MTP over USB),
  chosen by hand in the setup window (defined from HumanWare's guide and
  FAQ; not yet checked on a player).
- Or a Mechen M30 on Mechen's own firmware: music (MP3, FLAC, WAV and
  AIFF) and covers inside the songs on its card, chosen by
  hand in the setup window (defined from Mechen's manual; not yet checked
  on a player).
- Or any other player running **Rockbox**, with a **FAT32** disk, set up
  as "Other Rockbox player" (defined from Rockbox's source; not yet
  checked on a player).
- The card must be writable on a Mac: a card formatted **NTFS** on a
  Windows PC, or a locked SD card, can't be synced. QueueSync says so
  when you insert it.
- Music stored as **local, DRM-free files** in the Music app (MP3, AAC,
  Apple Lossless, WAV, AIFF). Apple Music subscription songs (DRM-protected,
  even when downloaded), older protected iTunes Store purchases, and songs
  only in iCloud are listed but can't be copied. Files are copied as they
  are unless you turn on conversion on the player's General tab (songs only:
  AAC, Apple Lossless, FLAC or WAV, made with the Mac's own encoders;
  FLAC, with its tags and cover, for players that play it but not Apple
  Lossless).
- For audiobooks, podcasts and photos: **Q2 Pod** firmware, version
  **1.3.0 or later** (the latest is recommended)
- For audiobooks: books **downloaded** in Apple Books that aren't protected
  (DRM), such as `.m4b` files you added yourself. Most audiobooks bought in
  the Apple Books store are protected.
- For podcasts: episodes **downloaded** in the Podcasts app
- For photos: your **Photos** library, which macOS asks you to allow once

## Install

**Download** (coming soon): signed and notarized by Apple, with everything,
including **Install Firmware** for Q2 Pod and stock firmware. Unzip it and
drag **QueueSync** to your Applications folder.

What changed in each build is in [CHANGELOG.md](CHANGELOG.md).

**Updating:** QueueSync doesn't check for new versions yet: download the new
one, quit QueueSync, and replace the copy in your Applications folder.

**Or build it yourself:**

1. Clone this repository.
2. In Terminal, from the repository folder, run:

   ```bash
   Scripts/install.sh
   ```

   It builds the Release version and installs **QueueSync** in your
   Applications folder (replacing an older copy). Run it again after updating
   the code.
   **QueueSync › About QueueSync** shows which build you have, e.g.
   `Version 0.1 (142 · 0e7d893)`: the build number counts git commits, and
   the hash says which one (`-dirty` means uncommitted changes). The script
   prints the same line when it finishes.

To work on the app instead, open `QueueSync.xcodeproj` in Xcode, select the
**QueueSync** scheme and **My Mac**, and press **⌘R**. Firmware install,
the update check and the player list download sit behind build flags (see
"Build flags" in [CODE_GUIDE](docs/CODE_GUIDE.md)).

The project signs locally ("Sign to Run Locally"), which is enough to run it
on your own Mac. To share builds, set your Apple Developer team in the target's
**Signing & Capabilities**.

Run the unit tests from the repository root:

```bash
swift test
```

New to the app? Read the [User Guide](docs/USER_GUIDE.md), with a page for
each player ([Shanling Q2](docs/guide/players/shanling-q2.md),
[HiBy R1](docs/guide/players/hiby-r1.md),
[Sansa Clip+](docs/guide/players/sansa-clip-plus.md),
[Sansa Clip Zip](docs/guide/players/sansa-clip-zip.md),
[iPod (5th generation)](docs/guide/players/ipod-video.md),
[iPod classic](docs/guide/players/ipod-classic.md),
[iPod mini](docs/guide/players/ipod-mini.md),
[HiFi Walker H2 / Surfans F20](docs/guide/players/hifiwalker-h2.md),
[Innioasis Y1](docs/guide/players/innioasis-y1.md),
[Innioasis Y2](docs/guide/players/innioasis-y2.md),
[Snowsky Echo Mini](docs/guide/players/snowsky-echo-mini.md),
[Snowsky Echo](docs/guide/players/snowsky-echo.md),
[Snowsky Disc](docs/guide/players/snowsky-disc.md),
[Snowsky Echo Nano](docs/guide/players/snowsky-echo-nano.md),
[Shanling M0 Pro](docs/guide/players/shanling-m0-pro.md),
[Shanling M1 Plus](docs/guide/players/shanling-m1-plus.md),
[HiBy R3 II (2025)](docs/guide/players/hiby-r3ii-2025.md),
[HiBy R3 Pro II](docs/guide/players/hiby-r3proii.md),
[TempoTec Variations V1](docs/guide/players/tempotec-variations-v1.md),
[TempoTec V3 Blaze](docs/guide/players/tempotec-v3-blaze.md),
[Hidizs AP80 Pro-X](docs/guide/players/hidizs-ap80-pro-x.md),
[Hidizs AP80 Pro Max](docs/guide/players/hidizs-ap80-pro-max.md),
[Surfans F28](docs/guide/players/surfans-f28.md),
[AiMoonsa B27](docs/guide/players/aimoonsa-b27.md),
[AGPTEK M3](docs/guide/players/agptek-m3.md),
[Ruizu X02](docs/guide/players/ruizu-x02.md),
[Fosi Audio DAP Neo](docs/guide/players/fosi-dap-neo.md),
[Sony Walkman](docs/guide/players/sony-walkman.md),
[Sony Walkman E390 series](docs/guide/players/sony-walkman-e390.md),
[Cowon Plenue D2](docs/guide/players/cowon-plenue-d2.md),
[SanDisk Clip Sport Plus](docs/guide/players/sandisk-clip-sport-plus.md),
[SanDisk Clip Sport](docs/guide/players/sandisk-clip-sport.md),
[SanDisk Clip Jam](docs/guide/players/sandisk-clip-jam.md),
[Lotoo PAW 6000](docs/guide/players/lotoo-paw-6000.md),
[Lotoo PAW GT2](docs/guide/players/lotoo-paw-gt2.md),
[Lotoo PAW Pico](docs/guide/players/lotoo-paw-pico.md),
[Shokz OpenSwim Pro](docs/guide/players/shokz-openswim-pro.md),
[Victor Reader Stream 3](docs/guide/players/humanware-victor-reader-stream-3.md),
[Mechen M30](docs/guide/players/mechen-m30.md),
[FiiO Android player](docs/guide/players/fiio-android.md),
[HiBy Android player](docs/guide/players/hiby-android.md),
[Sony Android Walkman](docs/guide/players/sony-android.md),
[Shanling Android player](docs/guide/players/shanling-android.md),
[iBasso Android player](docs/guide/players/ibasso-android.md),
[Astell & Kern Android player](docs/guide/players/astell-kern-android.md),
[Cayin Android player](docs/guide/players/cayin-android.md),
[Innioasis G3](docs/guide/players/innioasis-g3.md),
[Other Android player](docs/guide/players/android-other.md),
[Other Rockbox player](docs/guide/players/rockbox-other.md)), also in the app under
**Help › QueueSync Help**. Want to work on the code? Start with the
[Code Guide](docs/CODE_GUIDE.md) and [Contributing](CONTRIBUTING.md).

## Firmware compatibility

What each player can hold. This table is generated from the player
definitions; a test keeps it in step. Where a feature that's on rests on
very thin evidence (one owner, one review, one retailer, or song paths
no one documents), the app says on that tab of the player's page that
it's untested.

<!-- capability-table:start -->
|  | Q2: Shanling (stock) | Q2: Q2 Pod | R1: HiBy (stock) | R1: Sonix | Clip+: Rockbox | Clip Zip: Rockbox | iPod: Rockbox | iPod classic: Rockbox | iPod mini: Rockbox | H2 / F20: HiFi Walker (stock) | H2 / F20: Rockbox | Y1: Innioasis (stock) | Y2: Innioasis (stock) | Echo Mini: Snowsky (stock) | Echo: Snowsky (stock) | Disc: Snowsky (stock) | Echo Nano: Snowsky (stock) | M0 Pro: Shanling (stock) | M1 Plus: Shanling (stock) | R3 II: HiBy (stock) | R3 Pro II: HiBy (stock) | V1: TempoTec (stock) | V3 Blaze: TempoTec (stock) | AP80 Pro-X: Hidizs (stock) | AP80 Pro Max: Hidizs (stock) | F28: Surfans (stock) | B27: AiMoonsa (stock) | M3: AGPTEK (stock) | X02: Ruizu (stock) | DAP Neo: Fosi (stock) | Walkman: Sony (stock) | Walkman: Sony (stock) | Plenue D2: Cowon (stock) | Clip Sport Plus: SanDisk (stock) | Clip Sport: SanDisk (stock) | Clip Jam: SanDisk (stock) | PAW 6000: Lotoo (stock) | PAW GT2: Lotoo (stock) | PAW Pico: Lotoo (stock) | OpenSwim Pro: Shokz (stock) | Stream 3: HumanWare (stock) | M30: Mechen (stock) | FiiO: FiiO (Android) | HiBy: HiBy (Android) | Walkman: Sony (Android) | Shanling: Shanling (Android) | iBasso: iBasso (Android) | Astell & Kern: Astell & Kern (Android) | Cayin: Cayin (Android) | G3: Innioasis (Android) | Android player: Android | Rockbox player: Rockbox |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Music | ✅ | ✅ | ✅ including ALAC and AAC | ✅ including ALAC and AAC | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 Rockbox’s codecs; not yet checked on a device | ✅ in Files and Database | 🔶 Rockbox’s codecs; not yet checked on a device | ✅ in Files and Database | 🔶 HiFi Walker’s H2 manual lists MP3, AAC, FLAC, WAV and AIFF, not ALAC; not yet checked on a device | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 Innioasis’s docs: MP3, M4A and FLAC with tags; WAV and AIF play but show no titles; ALAC not named; not yet checked on a device | 🔶 Innioasis’s docs: MP3, M4A and FLAC with tags; WAV and AIF play but show no titles; ALAC not named; not yet checked on a device | 🔶 FiiO’s spec lists MP3, M4A, FLAC and WAV, not ALAC or AIFF; not yet checked on a device | 🔶 FiiO lists MP3, M4A, FLAC and WAV; AIFF not supported; not yet checked on a device | 🔶 FiiO’s spec lists all five, and FLAC; not yet checked on a device | 🔶 FiiO lists MP3, M4A, FLAC and WAV; AIFF not supported; not yet checked on a device | 🔶 Shanling’s spec page lists all five, and FLAC; not yet checked on a device | 🔶 Shanling’s spec page lists all five, and FLAC; not yet checked on a device | 🔶 HiBy’s spec; not yet checked on a device | 🔶 HiBy’s spec; not yet checked on a device | 🔶 TempoTec’s format list has no ALAC; not yet checked on a device | 🔶 HiFi Oasis lists all five for the V3, which it replaced; TempoTec gives only DSD and PCM rates; not yet checked on a device | 🔶 HiFi Oasis and Kakaku list all five; Hidizs gives only DSD and PCM rates; not yet checked on a device | 🔶 HiFi Oasis and a review list all five; Hidizs’s manual gives no formats; not yet checked on a device | 🔶 its manual lists MP3, AAC, M4A, FLAC, WAV and AIFF; ALAC isn’t named; not yet checked on a device | 🔶 its manual lists MP3, WMA, APE, FLAC and WAV, “not M4A”; not yet checked on a device | 🔶 its manual lists MP3, WMA, OGG, APE, FLAC, WAV and AAC-LC (not said to be in M4A files); not yet checked on a device | 🔶 its manual lists MP3, WAV, APE, WMA and FLAC; not yet checked on a device | 🔶 Fosi lists MP3, FLAC, WAV, M4A, APE and DSD, not ALAC or AIFF; FLAC blocks over 4,608 samples don’t play; not yet checked on a device | 🔶 Sony’s guides list all six; files of 4 GB or more don’t play; not yet checked on a device | 🔶 Sony’s guide lists MP3, AAC and WAV (WAV at 44.1 kHz, 16-bit only), not FLAC, Apple Lossless or AIFF; not yet checked on a device | 🔶 Cowon’s manual lists MP3, ALAC, FLAC, WAV and AIFF, not AAC; a review, an owner and a retailer say AAC plays; not yet checked on a device | 🔶 SanDisk’s file-type article lists MP3, AAC (files up to 15 minutes), 16-bit FLAC and WAV, not Apple Lossless or AIFF; seen only as a search snippet; not yet checked on a device | 🔶 SanDisk’s manual lists MP3, AAC and FLAC (and WMA, Ogg), not WAV, Apple Lossless or AIFF; not yet checked on a device | 🔶 SanDisk’s manual lists MP3 and AAC (and WMA), not FLAC, WAV, Apple Lossless or AIFF; not yet checked on a device | 🔶 Lotoo’s manuals for its touch players list WAV, MP3, FLAC, APE, Ogg, M4A and AAC, not Apple Lossless or AIFF; not yet checked on a device | 🔶 Lotoo’s GT2, Gold Touch Titanium and Mjolnir lists: WAV, MP3, FLAC, APE, Ogg, M4A and AAC, not Apple Lossless or AIFF; not yet checked on a device | 🔶 Lotoo’s manual lists MP3, AAC (M4A), Apple Lossless, FLAC, WAV and AIFF, among others; not yet checked on a device | 🔶 Shokz lists MP3, FLAC, WAV, AAC, M4A, APE and WMA; its manual: FLAC and WAV up to 24-bit and 96 kHz, AAC and M4A up to 48 kHz; not Apple Lossless or AIFF; not yet checked on a device | 🔶 HumanWare’s guide lists AAC (.m4a, .m4b), FLAC, MP3, Ogg Vorbis, Opus and WAV, not Apple Lossless or AIFF; folders and files play in alphabetical order; not yet checked on a device | 🔶 Mechen’s manual lists MP3, FLAC, WAV and AIFF among others; AAC plays in mono only; Apple Lossless isn’t listed; not yet checked on a device | 🔶 FiiO’s M27 spec lists all five; the M25, M33 R2R and DT11 specs all but AAC (“MP3, OGG, WMA, etc.”); the JM21, M21 and M23 pages give no list; not yet checked on a device | 🔶 HiBy’s specs list all five; HiBy Music skips songs under a minute unless you turn that off; not yet checked on a device | 🔶 Sony’s guides list all five; files of 4 GB or more don’t play; not yet checked on a device | 🔶 formats Android itself plays, plus AIFF from a review; Shanling doesn’t list Apple Lossless; not yet checked on a device | 🔶 iBasso’s manuals list all six formats; not yet checked on a device | 🔶 Astell & Kern’s manuals list all six formats; not yet checked on a device | 🔶 Cayin’s N7 table lists all six; the guides of the models named say only “all popular” formats; not yet checked on a device | 🔶 Innioasis’s manual lists MP3, M4A, AAC, FLAC and WAV, not Apple Lossless or AIFF; not yet checked on a device | 🔶 formats Android itself plays; not yet checked on a device | 🔶 Rockbox’s codecs; not yet checked on a device |
| Playlists | ✅ same folder and format as Q2 Pod | ✅ confirmed on Q2 Pod 1.8.9 | ✅ imported with Load playlist; confirmed on HiBy 1.6 | ✅ imported; confirmed on Sonix 1.3.3 | 🔶 relative .m3u8 from Rockbox’s source | 🔶 relative .m3u8 from Rockbox’s source | ✅ relative .m3u8 in Playlists | 🔶 relative .m3u8 from Rockbox’s source | ✅ relative .m3u8 in Playlists | ❌ only from the card’s root, path style unknown; off for now | 🔶 relative .m3u8 from Rockbox’s source | ❓ has Import M3U; folder and format unknown | ❓ has Import M3U; matches songs by file name | ❓ reads M3U since V4.0.0; how to write them isn’t documented | ❓ reads M3U since V2.0.0; how to write them isn’t documented | ❓ reads M3U since V2.40; how to write them isn’t documented | ❓ reads M3U since V2.0.0; how to write them isn’t documented | 🔶 M3U in _explaylist_data, imported on the player; reviewers write A:\ paths | 🔶 M3U in _explaylist_data, imported on the player; reviewers write A:\ paths | 🔶 HiBy’s X1600E FAQ: the R1’s format; not yet checked on a device | 🔶 HiBy’s X1600E FAQ: the R1’s format; not yet checked on a device | 🔶 a review: M3U in playlist_data, relative paths, Load playlist; not yet checked on a device | 🔶 V3 owners: M3U in playlist_data, Load playlist; the X1600E HiBy players’ format; not yet checked on a device | 🔶 Hidizs’s blog: M3U (not M3U8) in playlist_data; an owner: A:\ paths; not yet checked on a device | 🔶 HiFi Oasis: M3U in playlist_data, paths relative to the playlist; not yet checked on a device | ❌ made, imported and exported on the player; its manual gives no file format | ❌ only playlists made on the player; no M3U in its manual | ❌ only playlists made on the player; no M3U in its manual | ❌ only playlists made on the player; no M3U in its manual | ❌ reads no playlist files: four lists made on the player (firmware study; Fosi’s guide) | 🔶 inside MUSIC, paths from there: a WM1A owner’s report; Sony’s guides say M3U but not where; not yet checked on a device | ❓ plays playlists made by Sony’s apps, but Sony’s guide doesn’t name the file format or where the files go | ❓ Cowon calls its M3U support partial and unofficial: songs in the playlist’s own folder, by owners’ reports | ❓ SanDisk says .m3u files must sit beside their songs; owners report looser rules | ❓ SanDisk says .m3u files must sit beside their songs; owners report looser rules | ❓ SanDisk says .m3u files must sit beside their songs; an owner uses a Playlist folder instead | ❓ Lotoo’s manual describes only playlists made on the player; M3U support rests on one owner’s report | ❌ Lotoo’s manuals describe only playlists made on the player; no M3U support found | ❓ nothing on playlist files in Lotoo’s manual | ❓ nothing on playlist files from Shokz; its “playlists” are switched in the Shokz app or with the buttons | 🔶 HumanWare’s Stream 3 guide: a text file of songs in the root of $VRMusic, format not named; its Stream 2 guide says M3U only; not yet checked on a device | ❌ reads no playlist files: three lists made on the player (Mechen’s manual) | 🔶 FiiO’s FAQ for the JM21 and M21: .m3u at the top of the card, opened from Folder; not yet checked on a device | 🔶 HiBy Music imports .m3u; relative paths from the top of the card, as owners report; not yet checked on a device | 🔶 inside Music, paths from there: one app maker’s test on an NW-A300’s card; owners report the same on internal memory; not yet checked on a device | 🔶 an M6 owner’s relative .m3u from the card; other models unknown; not yet checked on a device | 🔶 iBasso documents .m3u but not its paths; a DX180 review saw relative ones list songs twice; not yet checked on a device | ❓ not documented; owners disagree on the folder and the song paths | ❓ not documented; one owner of an older model put .m3u files at the top of the card | 🔶 Innioasis documents importing .m3u, not how song paths are written; relative paths not yet checked on a device | 🔶 relative .m3u, imported in the music app; some apps can’t | 🔶 relative .m3u8 from Rockbox’s source |
| Album covers | ✅ after the library scan; slower than Q2 Pod | ✅ Cover Flow and Library; book and show covers not yet checked | ✅ confirmed on HiBy 1.6 | ✅ album list and Now Playing | ❌ no album art on its screen | 🔶 Now Playing, when the theme shows it | ✅ Now Playing, on the standard theme | 🔶 Now Playing, when the theme shows it | ✅ Now Playing, on the standard theme | ❌ needs a JPG named like each song, which QueueSync doesn’t write (HiFi Walker’s manual) | 🔶 Now Playing, when the theme shows it | 🔶 embedded art only: the better-Y mod adds cover files, so stock has none | 🔶 embedded art only, from the launcher’s code; Innioasis says nothing on album art | 🔶 embedded art only: square JPEG, 500 or 600 px; turn on cover display in Music settings (FiiO) | 🔶 embedded art only; shows with ID3v2.3 tags, not v2.4; FiiO: no PNG covers | 🔶 folder.jpg in each album folder; FiiO: embedded and external covers, JPG up to 1.35 MB; the file name is a sync app’s | ❓ a 0.91-inch OLED; no source mentions album art | 🔶 embedded art shows (HiFi Oasis) | 🔶 embedded art shows (HiFi Oasis); one owner says many ALAC files don’t show it | 🔶 HiBy’s guide: cover, front or folder pictures, or embedded | 🔶 HiBy’s guide: cover, front or folder pictures, or embedded | 🔶 a review: art over 350 px may not show | 🔶 a review: shows the cover (also as a screensaver); file rules from HiBy’s X1600E players | 🔶 an owner: cover.jpg in the album folder; shrink art that doesn’t show | 🔶 reviews: shows the cover (also as a screensaver); file rules from HiBy’s X1600E players | 🔶 its manual: shows a song’s own album art | ❓ its manual doesn’t mention album art | ❓ its manual doesn’t mention album art | ❓ its manual doesn’t mention album art | 🔶 Fosi: album artwork shown by default; art inside the songs (firmware study); size limit unknown, so 500 px | 🔶 covers inside the songs (Sony’s support pages, JPEG only); Sony’s folder picture, named after the album’s folder, isn’t written; not yet checked on a device | 🔶 Sony’s guide says covers may not show for songs copied with the Finder and to add the art in iTunes or Music Center; QueueSync puts it inside each song; size limit unknown, so 500 px; not yet checked on a device | 🔶 Cowon doesn’t document covers; owners say art inside the songs shows, and keep it to 800 px and 500 KB; 500 px; not yet checked on a device | 🔶 SanDisk’s manual: art up to 480 × 480 and 450 KB; QueueSync puts a 400 px cover inside each song; not yet checked on a device | 🔶 SanDisk’s manual: art up to 480 × 480 and 450 KB; an owner saw 480 px art hang it, so QueueSync uses 400 px inside each song; not yet checked on a device | ❓ the pages of SanDisk’s manual that could be read don’t mention album art | 🔶 Lotoo’s manual: the playback screen shows the album cover; reviews say art inside the songs shows; size limit not documented, 500 px; not yet checked on a device | 🔶 Lotoo’s manuals: the playback screen shows the album cover; size limit not documented, 500 px; not yet checked on a device | ❌ the PAW Pico has no screen (Lotoo’s manual), so there are no covers to show | ❌ the OpenSwim Pro has no screen, so there are no covers to show | ❌ the Stream 3 speaks and has no screen, so there are no covers to show | 🔶 Mechen’s manual: a small cover from inside each song, JPEG only, at most 640 × 640; not yet checked on a device | 🔶 FiiO Music can use an image in the song’s folder (FiiO’s app notes); not yet checked on a device | 🔶 cover.jpg in HiBy Music’s guide; not yet checked on a device | 🔶 Sony’s guides say JPEG and PNG covers show; inside the songs, from support pages for older Walkmans; not yet checked on a device | 🔶 a review’s imported songs showed their covers; cover.jpg unknown; not yet checked on a device | 🔶 a DX320 review saw embedded covers; owners disagree on cover.jpg; not yet checked on a device | 🔶 bliss’s guide says embedded covers show, but not in WAV or AIFF; not yet checked on a device | 🔶 Cayin’s manuals show album art in Cayin Music but don’t say where it comes from; not yet checked on a device | 🔶 Innioasis’s manual has an album cover setting but doesn’t say where covers come from; not yet checked on a device | 🔶 cover.jpg; depends on the music app | 🔶 Now Playing, when the theme shows it |
| Audiobooks | ❌ needs Q2 Pod | ✅ with chapters and your place | 🔶 HiBy’s firmware notes: m4b support added in 1.4; listed with your music on HiBy 1.6; Power-off memory playback resumes the last song for the whole player, not yet checked on a device | ✅ with your place | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | ✅ with your place; turn on Automatic Resume | 🔶 turn on Automatic Resume | ✅ with your place; turn on Automatic Resume | ❌ HiFi Walker’s and Surfans’ manuals say it plays audiobooks; Memory Play › Last Position keeps one place for the whole player; .m4b (Apple Books’ format) isn’t listed, so off until that’s settled | 🔶 turn on Automatic Resume | 🔶 in Audiobooks, with your place | 🔶 in Audiobooks, with your place and speed | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start or changelog (Reading is for text e-books) | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start or FAQ | 🔶 Shanling’s V1.7 firmware notes: m4b support added; Resume Mode › Location keeps your place for the whole player; no audiobook view; not yet checked on a device | ❌ not mentioned in Shanling’s quick start or firmware notes | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned in Hidizs’s manual (its e-book reader is text only) | ❌ not mentioned in Hidizs’s manual (its e-book reader is text only) | ❌ not mentioned in Surfans’ manual (its e-books are text only) | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in Fosi’s manual (its e-book screen is text only) | ❌ not mentioned in Sony’s Help Guides | ❌ not mentioned in Sony’s Help Guide | ❌ not mentioned in Cowon’s manual | 🔶 in Audiobooks, with your place in each file (SanDisk’s manual); AAC files over about 15 minutes may not play | ❌ SanDisk’s manual: Books plays only Audible audiobooks, from the Audible folder | ❌ SanDisk’s manual: the Audiobooks menu plays only Audible books, from the Audible folder | ❌ not mentioned in Lotoo’s manuals | ❌ not mentioned in Lotoo’s manuals | ❌ not mentioned in Lotoo’s manual | 🔶 Shokz’s manual says to copy audiobooks on like music, and its storage guide suggests an audiobooks folder; no place kept per book is described; not yet checked on a device | 🔶 HumanWare’s guide: Other Books, one subfolder per book, with your place and bookmarks kept for each book; .m4b plays; chapters not mentioned; not yet checked on a device | ❌ Mechen’s manual: audiobooks can be copied on and play, and it resumes after power off; no bookmarks; .m4b (Apple Books’ format) isn’t listed and AAC plays in mono only, so off until that’s settled | ❌ not mentioned in FiiO’s manuals or FiiO Music’s release notes | ❌ not mentioned in HiBy’s guide to HiBy Music | ❌ not mentioned in Sony’s Help Guides | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | 🔶 turn on Automatic Resume |
| Podcasts | ❌ needs Q2 Pod | ✅ with your place | ❌ HiBy doesn’t mention podcasts; needs Sonix | ✅ Streaming › Podcasts, with your place | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | ✅ turn on Automatic Resume | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | ❌ HiFi Walker doesn’t mention podcasts | 🔶 turn on Automatic Resume | 🔶 in Audiobooks, with your place; listed with the books | 🔶 in Audiobooks, with your place; listed with the books | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start or changelog | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start or FAQ | ❌ Shanling doesn’t mention podcasts | ❌ not mentioned in Shanling’s quick start or firmware notes | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned in Hidizs’s manual | ❌ not mentioned in Hidizs’s manual | ❌ not mentioned in Surfans’ manual | ❌ not mentioned in the maker’s manual | ❌ not mentioned in the maker’s manual | ❌ not mentioned in the maker’s manual | ❌ not mentioned in Fosi’s manual | ❌ not mentioned on the player in Sony’s Help Guides (only for its computer software) | ❌ not mentioned on the player in Sony’s Help Guide (only for its computer software) | ❌ not mentioned in Cowon’s manual | 🔶 in Podcasts, with your place in each episode (SanDisk’s manual) | 🔶 in Podcasts, with your place in each episode (SanDisk’s manual and owners); not yet checked on a device | 🔶 SanDisk’s manual: Books › Podcasts lists episodes newest first and saves your place in a .pos file; owners say it doesn’t keep their place; the folder name comes from the other Clips; not yet checked on a device | ❌ not mentioned in Lotoo’s manual | ❌ not mentioned in Lotoo’s manuals | ❌ not mentioned in Lotoo’s manual | 🔶 Shokz’s storage guide suggests a podcasts folder; no podcast section or place kept per episode is described; not yet checked on a device | 🔶 HumanWare’s guide: Saved Podcasts, one folder per show, each episode a book with your place and bookmarks; not yet checked on a device | ❌ not mentioned in Mechen’s manual | ❌ not mentioned in FiiO’s manuals or FiiO Music’s release notes | ❌ not mentioned in HiBy’s guide to HiBy Music | ❌ not mentioned in Sony’s Help Guides | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ no mention found from the maker | 🔶 turn on Automatic Resume |
| Photos | ❌ needs Q2 Pod | ✅ Library › Photos | ❌ no photo viewer | ❌ no photo library | ❌ no photo library | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | ❌ no photo library | ❌ no photo viewer in HiFi Walker’s manual | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | 🔶 Photo App, in Photos; not yet checked on a device | 🔶 Photo App, in Photos; not yet checked on a device | ❌ no photo viewer in FiiO’s guide | ❌ no photo viewer in FiiO’s guide | ❓ not documented | ❌ no photo viewer in FiiO’s guide | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❌ no photo viewer | ❓ not set up yet: its screen size isn’t known | ❓ not set up yet: its screen size isn’t known | ❓ not set up yet: its screen size isn’t known | ❌ no photo viewer in Fosi’s guide | ❌ no photo viewer in Sony’s guides | 🔶 in PICTURE, shown landscape (Sony’s guide); not yet checked on a device | ❌ no picture viewer in Cowon’s manual | ❌ no photo viewer in SanDisk’s manual | ❌ no photo viewer in SanDisk’s manual | ❌ no photo viewer in SanDisk’s manual | ❌ no picture viewer in Lotoo’s manual | ❌ no picture viewer in Lotoo’s manuals | ❌ no screen (Lotoo’s manual) | ❌ no screen | ❌ no screen | ❌ Mechen’s manual: no pictures | ❓ not set up yet | ❓ not set up yet | ❓ not set up yet | ❓ not set up yet | ❓ not set up yet | ❓ not set up yet | ❓ not set up yet | 🔶 Gallery app, albums by folder (Innioasis’s manual); screen size 480 × 800 from a retailer’s G1 listing; not yet checked on a device | ❓ not set up yet | ❌ no photo library |
| Audio formats | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC | MP3, AAC, FLAC | MP3, AAC, FLAC, WAV | MP3, AAC, FLAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV, AIFF | MP3, FLAC, WAV | MP3, FLAC, WAV | MP3, FLAC, WAV | MP3, AAC, FLAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV | MP3, AAC, FLAC | MP3, AAC | MP3, AAC, FLAC, WAV | MP3, AAC, FLAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV | MP3, AAC, FLAC, WAV | MP3, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, ALAC, FLAC, WAV, AIFF | MP3, AAC, FLAC, WAV | MP3, AAC, FLAC, WAV | MP3, AAC, ALAC, FLAC, WAV, AIFF |

✅ checked on a player · 🔶 on, from documentation or user reports; not yet checked on a player · ❓ off: might work, not tried · ❌ not supported
<!-- capability-table:end -->

Running firmware not listed here? Pick **Other or modified firmware…** when
you set up the player and say what it's based on: one of the player's
listed firmwares, Rockbox, or **Not sure** (music only). QueueSync starts a
custom player from those settings, and you change only what your firmware
does differently.

Firmware install and update notices are in the GitHub build only:

- **Q2 Pod:** installs the latest GitHub release (checksum-verified) and
  tells you when a new one is out.
- **Shanling stock:** installs a file you download from Shanling's page, or
  the copy saved on your Mac; no update checks (Shanling's page can change
  at any time).
- **Sonix (HiBy R1):** installs the latest GitHub release (checksum-verified).
  No update notices: Sonix updates itself over Wi‑Fi.
- **HiBy R1 stock:** downloads stock 1.6 from a community copy on GitHub
  (HiBy offers no download), accepted only with its known checksum, and
  installs the copy saved on your Mac.
- **Rockbox (Sansa Clip+, Clip Zip, iPods and other players):** none. Install and update Rockbox
  with its own installer.

Audiobooks, podcasts and photos need **Q2 Pod 1.3.0 or later** (the latest is
recommended): 1.3.0 is the first release that keeps podcast episodes out of
the music albums and artists.

Every player and firmware fact lives in its player definition, resolved
into a `DeviceProfile`: what a firmware can hold (playlists, covers,
audiobooks, podcasts, photos) decides its tabs, settings and folders, and
firmware install, update checks, Q2 Pod data backup and Cover Flow steps
are named extensions, so other players and firmware can be added without
firmware checks in the app ([docs/PLAYERS.md](docs/PLAYERS.md)). The app's
words name the player from its definition too ("On Q2", "Show Q2 Music"),
and say "your player" when none is connected. Players you set up yourself
use the same definitions, checked before they're saved, with no
player-only extensions. The built-in players are written one file per
player in `PlayerDefinitions/`, where players on the same platform can
share a family base; `swift run make-players` builds the app's
`BuiltInPlayers.json` from them, and a test checks it's up to date. Some details were documented before a Q2 was available
for testing; see [docs/DEVICE_CHECKS.md](docs/DEVICE_CHECKS.md) and
[docs/research/SHANLING_Q2.md](docs/research/SHANLING_Q2.md). The HiBy
R1 was checked on Sonix 1.3.3 and, for music, playlists and covers, on
HiBy's stock firmware 1.6
([docs/research/HIBY_R1.md](docs/research/HIBY_R1.md)).
Rockbox on the iPod 5th generation was defined from Rockbox's source
([docs/research/ROCKBOX_IPOD_VIDEO.md](docs/research/ROCKBOX_IPOD_VIDEO.md))
and checked on a 5.5G; the iPod classic and iPod mini are from the same
source and Rockbox's manual
([docs/research/ROCKBOX_IPOD_CLASSIC_MINI.md](docs/research/ROCKBOX_IPOD_CLASSIC_MINI.md)):
the mini was checked on a flash-modded one, the classic not yet on a
player. Rockbox on the Sansa Clip+ and Clip Zip, the first players with built-in
memory and a card, is from Rockbox's source
([docs/research/ROCKBOX_CLIP.md](docs/research/ROCKBOX_CLIP.md)), and so
is Rockbox on the HiFi Walker H2 and Surfans F20
([docs/research/ROCKBOX_EROSQ.md](docs/research/ROCKBOX_EROSQ.md)).
"Other Rockbox player" uses what's common to them
([docs/research/ROCKBOX.md](docs/research/ROCKBOX.md)). The Innioasis Y1 is
from Innioasis's documentation and users' reports
([docs/research/INNIOASIS_Y1.md](docs/research/INNIOASIS_Y1.md)), and the
Innioasis Y2 from the Y1's firmware, which it shares, and users' reports
([docs/research/INNIOASIS_Y2.md](docs/research/INNIOASIS_Y2.md)). The
Snowsky Echo Mini, Echo and Disc are from FiiO's firmware notes and quick
start guides and users' reports ([docs/research/SNOWSKY.md](docs/research/SNOWSKY.md)).

## Credits

- **[Q2 Pod](https://github.com/DiamondBond/q2-pod)** by DiamondBond (GPL-3.0):
  its README, `docs/internals.md`, `docs/discovery.md` and user guide are the
  source of the card layout, playlist folder and format, reserved items and
  library behavior QueueSync relies on. No Q2 Pod code is included.
- **Shanling** for the Q2 Quick Start Guide.
- **[Rockbox](https://www.rockbox.org)** (GPL-2.0): its source and manual are
  the source of the Sansa Clip+, Clip Zip, iPod 5th generation, iPod classic, iPod mini and HiFi
  Walker H2 / Surfans F20 facts
  (USB identity, drives, sectors, playlists, album art, menus). No Rockbox code is included.
- **[LAME](https://lame.sourceforge.io)** 3.100 (LGPL): the MP3 encoder for
  converting songs to MP3, since macOS has none. It's included unchanged, as
  the separate, replaceable `LAME.framework` inside the app; its source and
  licence are in [Vendor/lame](Vendor/lame).
- **[iTunes Export](https://www.ericdaugherty.com/dev/itunesexport/)** by Eric
  Daugherty, used only as a reference for playlist-export edge cases. No code
  is borrowed or bundled (its repository doesn't state a license).

## License

Copyright © 2026 PaleoLabs and QueueSync contributors.

QueueSync is free software, released under the
[GNU General Public License v3.0](LICENSE). You can use, study, share and
improve it; if you distribute changed versions, they must stay open under the
same license. The bundled LAME library keeps its own license, the LGPL, in
[Vendor/lame](Vendor/lame). It comes with **no warranty**, to the extent
permitted by law. Contributions are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).
Planned features and known issues are in
[GitHub Issues](https://github.com/PaleoLabs/QueueSync/issues).

## Trademarks

QueueSync is an independent project, not affiliated with, endorsed or sponsored
by Shanling, SanDisk, Apple, the Q2 Pod project or the Rockbox project. Apple, Apple Music, Finder, iPod,
iTunes, Mac, macOS, SF Symbols and Time Machine are trademarks of Apple Inc.,
registered in the U.S. and other countries. Shanling and Q2 are trademarks of
their respective owner. All other names are the property of their respective
owners and are used only to describe compatibility.
