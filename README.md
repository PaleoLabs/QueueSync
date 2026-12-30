<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
    <img src="docs/images/hero-light.png" alt="QueueSync. Your Music. Your Player. An iPod mini's page in QueueSync, with artists checked, three more players in the sidebar and a nearly full storage bar" width="900">
  </picture>
</p>

<p align="center">
  <b>Sync the music, audiobooks, podcasts and photos on your Mac to your music player, the way Finder syncs an iPod.</b>
</p>

<p align="center">
  Shanling Q2 · HiBy R1 · iPods and others on Rockbox · <a href="docs/COMPATIBILITY.md">dozens more players</a> · or describe your own
</p>

<p align="center">
  <a href="https://emediadesigns.com/queuesync">emediadesigns.com/queuesync</a>
</p>

<p align="center">
  <b><a href="https://github.com/PaleoLabs/QueueSync/releases/latest">Download for Mac</a></b> · free · Apple silicon, macOS 15 or later
</p>

<p align="center">
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-0A54DB?logo=apple&logoColor=white">
  <img alt="Swift 6.2" src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-0A84FF">
  <a href="https://buymeacoffee.com/paleodev"><img alt="Buy Me a Coffee" src="https://img.shields.io/badge/Buy%20Me%20a%20Coffee-support-FFDD00?logo=buymeacoffee&logoColor=black"></a>
</p>

Remember plugging in an iPod? It showed up in the sidebar, you checked the
music you wanted, clicked **Sync**, and that was it. Everything just stayed
up to date.

Today's music players are wonderful little things, but on a Mac they're just
drives. No sidebar, no sync, no playlists. **QueueSync brings that iPod
experience back.** Plug in your player and it appears in the sidebar.
Choose your artists, albums, genres and playlists, preview exactly what will
change, and click **Sync**. Next time, only what's new is copied.

Your library stays where it is, in the Music app, and your player becomes one
more device it syncs to.

**[Highlights](#highlights)** · **[What it can't sync](#what-it-cant-sync)** ·
**[Players](#players)** · **[Safe by design](#safe-by-design)** ·
**[Install](#install)** · **[User Guide](docs/USER_GUIDE.md)**

## Highlights

### 🎵 Pick your music, the familiar way
Sync your **entire library**, or choose just the **artists, albums, genres and
playlists** you want. Add a new album by an artist you've chosen, and it
syncs on its own.

### 👀 See every change before it happens
The **Ready to Sync** preview shows how many items will be added, updated
and removed, one number each; click one to list just those under
**Details**, which also has the full table and every change. It says how
much space is left afterwards. Nothing changes
until you click **Sync**. Like Finder, it removes what you stop syncing, and
asks before touching files it didn't put there. Rather skip it? Choose
**Sync Now** from the **Sync** button's menu: the preview then opens only
when something needs you.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/details-dark.png">
    <img src="docs/images/details-light.png" alt="The Ready to Sync preview with Details open, listing each song to be added" width="800">
  </picture>
</p>

### ⚡️ Fast, incremental syncs
Only new or changed songs are copied. Fix a song's tags or artwork in Music,
and they're fixed on your player too.

### 📋 Playlists that actually make it
Regular, smart and Genius playlists, written the way your player reads them.

### 📚 Audiobooks, podcasts and photos too
Audiobooks from **Apple Books**, the episodes you've downloaded in
**Podcasts**, and albums from **Photos**, sized for your player's screen.
Each goes where your player looks for it. What a player can hold depends on
the player and its firmware: see [Players](#players).

### 🔎 Browse your library against your player
Browsers for your music, books, episodes and photos mark what's on your
player, what the next sync adds and what can't be copied, even with the
player unplugged, in a narrow column headed by a headphones icon. Drag
their columns into your own order and hide the ones you don't need.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/browser-dark.png">
    <img src="docs/images/browser-light.png" alt="The Artists browser, with green checks for what is on the iPod and Song Info open" width="800">
  </picture>
</p>

### 🔄 Songs your player can't play, converted on the way
Apple Lossless on a player that doesn't play it? QueueSync can make AAC, MP3,
Apple Lossless, FLAC or WAV copies, whichever the player plays, and smaller
copies of lossless songs so more music fits. Your files on the Mac are never
changed.

### 🖼️ Album covers
Made from Music's own artwork, as a picture in each album's folder or inside
the songs, whichever your player shows.

### 🔌 Plug in and forget
**Auto-sync** when your player connects, or have QueueSync ask first. It can
eject the player when it's done, lives in the menu bar when you want it out of
the way, and can run **your own scripts** before or after a sync.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/general-dark.png">
    <img src="docs/images/general-light.png" alt="An iPod's General tab, with the auto-sync, covers and conversion settings" width="800">
  </picture>
</p>

### 🛠️ Firmware, handled
On the Shanling Q2 and HiBy R1, switch between the maker's firmware and
**[Q2 Pod](https://github.com/DiamondBond/q2-pod)** or
**[Sonix](https://github.com/Tartarus6/sonix-player)**. QueueSync checks the
file, copies it to the card and walks you through the update on the player.
On other players, a tab that needs another firmware links to its page.

### 🧰 Card tools
**Verify Card** checks that every file QueueSync put on the card is still what
was written, and makes anything damaged again. On Q2 Pod, you can also back up and restore its
ratings, EQ presets and settings (*experimental: not yet tested on a real
Q2*).

The [User Guide](docs/USER_GUIDE.md) covers all of it, step by step.

## What it can't sync

QueueSync copies **your own files**, not copy-protected ones:

- **Apple Music subscription songs**, even ones downloaded for offline
  listening. Apple protects them so they only play in Apple's apps.
- **Songs only in iCloud**, not downloaded to your Mac.
- **Most audiobooks bought in Apple Books**, and some paid podcast episodes.
- **Video**, from any app.

What does sync: music you've ripped from CDs, bought from the iTunes Store
(DRM-free since 2009), downloaded from Bandcamp or elsewhere, or added
yourself, in MP3, AAC, Apple Lossless (ALAC), WAV and AIFF; audiobooks you
added to Apple Books yourself, such as `.m4b` files; downloaded podcast
episodes; and your photos.

QueueSync lists everything it can't copy, so you always know what's left out.
It never imports files: to add something, add it to Music, Books, Podcasts or
Photos first.

## Players

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/players-dark.png">
    <img src="docs/images/players-light.png" alt="The player list, with a search box and players grouped by maker" width="800">
  </picture>
</p>

**Checked on a real player:** Shanling Q2, HiBy R1, and the iPod 5.5G and
iPod mini on Rockbox.

| Player | Music | Playlists | Covers | Audiobooks | Podcasts | Photos |
| --- | :---: | :---: | :---: | :---: | :---: | :---: |
| Shanling Q2, Shanling's firmware | ✅ | ✅ | ✅ | – | – | – |
| Shanling Q2, Q2 Pod | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| HiBy R1, HiBy's firmware | ✅ | ✅ | ✅ | 🔶 | – | – |
| HiBy R1, Sonix | ✅ | ✅ | ✅ | ✅ | ✅ | – |
| iPod 5.5G, Rockbox | ✅ | ✅ | ✅ | ✅ | ✅ | 🔶 |
| iPod mini, Rockbox | ✅ | ✅ | ✅ | ✅ | 🔶 | – |

✅ checked on the player · 🔶 on, not yet checked on the player · – not synced

**Also known to QueueSync**, from their makers' documentation and owners'
reports, not yet checked on a player:

- **On their own firmware:** players from Shanling, HiBy, Innioasis, Snowsky,
  TempoTec, Hidizs, HiFi Walker, Surfans, AiMoonsa, AGPTEK, Ruizu, Mechen,
  Fosi Audio, Sony, Cowon, SanDisk, Lotoo, Shokz and HumanWare
- **On Sonix:** HiBy R3 Pro II
- **On Rockbox:** iPod classic, SanDisk Sansa Clip+ and Clip Zip, HiFi Walker
  H2 / Surfans F20, and any other Rockbox player
- **Android players**, with the memory card in a card reader: FiiO, HiBy,
  Sony, Shanling, iBasso, Astell & Kern, Cayin, Innioasis and others

**[See every model, and what each one can hold →](docs/COMPATIBILITY.md)**

**Yours isn't listed?** The custom player wizard walks you through adding it,
and works with most players that show up on your Mac as a drive.

## Safe by design

QueueSync was built so that the worst thing that can go wrong is a bad sync
to the player, which you fix by syncing again.

- **Your libraries are only read.** QueueSync never changes Music, Books,
  Podcasts or Photos. The App Sandbox gives it read-only access to `~/Music`,
  so macOS itself blocks any write there. Music on another drive or in another
  folder is read only once you allow it, read-only too. (A script you add yourself runs
  outside that sandbox.)
- **Only what QueueSync put there is removed without asking.** That's what
  you no longer sync, or deleted from your Mac. A sync that starts without
  the preview stops at it when most of the songs QueueSync put there aren't
  in the current Music library. Files it didn't put there are left alone
  unless you choose to delete them.
- **Your own files on the player aren't replaced.** Names are checked when
  the sync is planned, and again just before each song, book, episode,
  photo, cover or playlist is copied.
- **The right drive, every time.** A card is recognized by its unique ID,
  which you confirm once, and every change passes a single checker that
  refuses anything outside it.
- **It stops when something looks wrong.** If your library looks empty or can't
  be read, or the card can't be read, the sync stops before it changes
  anything. When the drive with your music isn't connected, the songs already
  on the player stay. An empty (0-byte) file never replaces the good copy on
  the player.
- **Firmware only when you ask.** It's checked before and after it's copied,
  and the player's own updater installs it.
- **Private.** The only network access is for firmware, and daily checks for
  new players and new versions of QueueSync, which you can turn off. Nothing
  about you or your library is ever sent anywhere.

Keep a backup of your Mac all the same, with Time Machine or another app. How
it works underneath is in the
[Code Guide](docs/CODE_GUIDE.md#5-safety-design).

## Requirements

- A Mac with Apple silicon, running macOS 15 (Sequoia) or later
- A [player QueueSync knows](docs/COMPATIBILITY.md), or most others that show
  up on your Mac as a drive
- A card or built-in memory your Mac can write to: **exFAT** or **FAT32**,
  depending on the player, not NTFS

## Install

**[Download QueueSync](https://github.com/PaleoLabs/QueueSync/releases/latest)**,
signed and notarized by Apple. Unzip it and drag **QueueSync** to your
Applications folder. QueueSync tells you when there's a new version; to
update, download it, quit QueueSync and replace the old copy.

**Or build it yourself**, with Xcode 27.2 or later. Clone this repository,
then run this from its folder in Terminal:

```bash
Scripts/install.sh
```

It builds the Release version and installs **QueueSync** in your Applications
folder, replacing an older copy. Run it again after updating the code.

**Coming from Q2 Sync?** QueueSync replaces it. Your card has to be erased and
synced fresh, once, but you can import what you had selected:
[here's how](docs/USER_GUIDE.md#coming-from-q2-sync).

New to the app? Start with the [User Guide](docs/USER_GUIDE.md), also in the
app under **Help › QueueSync Help**. What changed in each build is in the
[CHANGELOG](CHANGELOG.md).

## Contributing

Bug reports, player reports and pull requests are welcome: see
[CONTRIBUTING.md](CONTRIBUTING.md), or choose **Help › Report a Problem…** or
**Help › Send a Player Report…** in the app. You don't need a GitHub account.
What you see on a player we haven't checked is especially useful. Planned features and known issues are in
[GitHub Issues](https://github.com/PaleoLabs/QueueSync/issues).

To work on the code, open `QueueSync.xcodeproj` in Xcode, select the
**QueueSync** scheme and **My Mac**, and press **⌘R**. Run the unit tests
with `swift test`. The [Code Guide](docs/CODE_GUIDE.md) explains the rest.

## Credits

Much of QueueSync's code is written with Claude, an AI assistant. The ideas,
the design and the decisions are the maintainer's, who tests it on their own
players and library.

- **[Q2 Pod](https://github.com/DiamondBond/q2-pod)** by DiamondBond (GPL-3.0):
  its README, `docs/internals.md`, `docs/discovery.md` and user guide are the
  source of the card layout, playlist folder and format, reserved items and
  library behavior QueueSync relies on. No Q2 Pod code is included.
- **Shanling** for the Q2 Quick Start Guide.
- **[Rockbox](https://www.rockbox.org)** (GPL-2.0): its source and manual are
  the source of the Sansa Clip+, Clip Zip, iPod (5th generation), iPod classic, iPod mini and HiFi
  Walker H2 / Surfans F20 facts
  (USB identity, drives, sectors, playlists, album art, menus). No Rockbox code is included.
- **[LAME](https://lame.sourceforge.io)** 3.100 (LGPL): the MP3 encoder for
  converting songs to MP3, since macOS has none. It's included unchanged, as
  the separate, replaceable `LAME.framework` inside the app; its source and
  license are in [Vendor/lame](Vendor/lame).
- **[iTunes Export](https://www.ericdaugherty.com/dev/itunesexport/)** by Eric
  Daugherty, used only as a reference for playlist-export edge cases. No code
  is borrowed or bundled (its repository doesn't state a license).

## Support

QueueSync is free and open source. If it's useful to you, you can
[buy me a coffee](https://buymeacoffee.com/paleodev), also in the app's Help
menu.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-support-yellow?logo=buymeacoffee)](https://buymeacoffee.com/paleodev)

## License

Copyright © 2026 PaleoLabs and QueueSync contributors.

QueueSync is free software, released under the
[GNU General Public License v3.0](LICENSE). You can use, study, share and
improve it; if you distribute changed versions, they must stay open under the
same license. The bundled LAME library keeps its own license, the LGPL, in
[Vendor/lame](Vendor/lame). It comes with **no warranty**, to the extent
permitted by law.

## Trademarks

QueueSync is an independent project, not affiliated with, endorsed or sponsored
by Apple, the makers of the players it supports, or the Q2 Pod, Sonix or
Rockbox projects. Apple, Apple Music, Finder, iPod,
iTunes, Mac, macOS, SF Symbols and Time Machine are trademarks of Apple Inc.,
registered in the U.S. and other countries. Shanling and Q2 are trademarks of
their respective owner. All other names are the property of their respective
owners and are used only to describe compatibility.
