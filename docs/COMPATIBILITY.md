# Players and Firmware

Every player QueueSync knows, what it can sync to each one, and how that's
known. For how to connect a player and update its library, see its page,
linked below; the pages are also in the app under **Help › QueueSync Help**.

- [Checked on a real player](#checked-on-a-real-player)
- [Every player](#every-player)
- [What each player can hold](#what-each-player-can-hold)
- [Firmware or a player that isn't listed](#firmware-or-a-player-that-isnt-listed)
- [Installing firmware](#installing-firmware)
- [Where the facts come from](#where-the-facts-come-from)

## Checked on a real player

- **Shanling Q2**, on Shanling's firmware and on Q2 Pod
- **HiBy R1**, on HiBy's firmware 1.6 (music, playlists and covers) and on
  Sonix 1.3.3
- **iPod 5.5G** on Rockbox
- **iPod mini** on Rockbox (a flash-modded one)

The others are defined from their makers' documentation, Rockbox's source
and owners' reports, not yet checked on a player. If yours is one of them,
[what you see on it](../CONTRIBUTING.md#players) is very helpful.

## Every player

Drives are formatted **exFAT** or **FAT32** unless the list says otherwise.
A card formatted **NTFS** on a Windows PC, or a locked SD card, can't be
synced; QueueSync says so when you insert it.

**Recognized** means QueueSync knows the player when you connect it by USB.
Choose the others by hand in the setup window, once.

### Players with their own firmware

| Player | Firmware | Syncs to | Recognized |
| --- | --- | --- | --- |
| [Shanling Q2](guide/players/shanling-q2.md) | Shanling or Q2 Pod | Card | Yes |
| [Shanling M0 Pro](guide/players/shanling-m0-pro.md) | Shanling | Card | No |
| [Shanling M1 Plus](guide/players/shanling-m1-plus.md) | Shanling | Card | No |
| [HiBy R1](guide/players/hiby-r1.md) | HiBy (1.2 or later) or Sonix | Card | Yes |
| [HiBy R3 II (2025)](guide/players/hiby-r3ii-2025.md) | HiBy (1.1 or later) | Card | No |
| [HiBy R3 Pro II](guide/players/hiby-r3proii.md) | HiBy or Sonix | Card | Yes |
| [Innioasis Y1](guide/players/innioasis-y1.md) | Innioasis | Its internal card | No |
| [Innioasis Y2](guide/players/innioasis-y2.md) | Innioasis | Built-in memory and card | No |
| [Snowsky Echo Mini](guide/players/snowsky-echo-mini.md) | Snowsky | Card | No |
| [Snowsky Echo](guide/players/snowsky-echo.md) | Snowsky | Card | No |
| [Snowsky Echo Nano](guide/players/snowsky-echo-nano.md) | Snowsky | Card | No |
| [Snowsky Disc](guide/players/snowsky-disc.md) | Snowsky | Card | No |
| [TempoTec Variations V1](guide/players/tempotec-variations-v1.md) | TempoTec | Card | No |
| [TempoTec V3 Blaze](guide/players/tempotec-v3-blaze.md) | TempoTec | Card | No |
| [Hidizs AP80 Pro-X](guide/players/hidizs-ap80-pro-x.md) | Hidizs | Card | No |
| [Hidizs AP80 Pro Max](guide/players/hidizs-ap80-pro-max.md) | Hidizs | Card | No |
| [HiFi Walker H2 / Surfans F20](guide/players/hifiwalker-h2.md) | HiFi Walker (or Rockbox, below) | Card (FAT32) | No |
| [Surfans F28](guide/players/surfans-f28.md) | Surfans | Card | No |
| [AiMoonsa B27](guide/players/aimoonsa-b27.md) | AiMoonsa | Card | No |
| [AGPTEK M3](guide/players/agptek-m3.md) | AGPTEK | Card | No |
| [Ruizu X02](guide/players/ruizu-x02.md) | Ruizu | Card | No |
| [Mechen M30](guide/players/mechen-m30.md) | Mechen | Card | No |
| [Fosi Audio DAP Neo](guide/players/fosi-dap-neo.md) | Fosi | Card (FAT32) | No |
| [Sony Walkman](guide/players/sony-walkman.md) before Android (NW-A30, A40 and A50 series, NW-ZX300, NW-WM1A, WM1Z) | Sony | Built-in memory and card | No |
| [Sony Walkman E390 series](guide/players/sony-walkman-e390.md) (NW-E393, E394, E395, E393L, E394L) | Sony | Built-in memory | No |
| [Cowon Plenue D2](guide/players/cowon-plenue-d2.md) | Cowon | Built-in memory and card (FAT32) | No |
| [SanDisk Clip Sport Plus](guide/players/sandisk-clip-sport-plus.md) | SanDisk | Built-in memory (FAT32) | No |
| [SanDisk Clip Sport](guide/players/sandisk-clip-sport.md) | SanDisk | Built-in memory and card (FAT32) | No |
| [SanDisk Clip Jam](guide/players/sandisk-clip-jam.md) | SanDisk | Built-in memory and card (FAT32) | No |
| [Lotoo PAW 6000](guide/players/lotoo-paw-6000.md) | Lotoo | Card | No |
| [Lotoo PAW GT2](guide/players/lotoo-paw-gt2.md) (also the Gold Touch, Gold Touch Titanium and Mjolnir) | Lotoo | Card | No |
| [Lotoo PAW Pico](guide/players/lotoo-paw-pico.md) | Lotoo | Built-in memory (exFAT) | No |
| [Shokz OpenSwim Pro](guide/players/shokz-openswim-pro.md) swimming headphones | Shokz | Built-in memory | No |
| [HumanWare Victor Reader Stream 3](guide/players/humanware-victor-reader-stream-3.md) talking book player | HumanWare | SD card, in a card reader | No |

### Players running Rockbox

All use FAT32. Install and update Rockbox with its own installer.

| Player | Syncs to | Recognized |
| --- | --- | --- |
| [iPod (5th generation)](guide/players/ipod-video.md), 5G and 5.5G (RockWheel, built on Rockbox, works too, except photos) | Its disk, formatted for Windows | Yes |
| [iPod classic](guide/players/ipod-classic.md), 6th and 7th generation, flash mods too | Its disk, formatted for Windows | Yes |
| [iPod mini](guide/players/ipod-mini.md), 1st and 2nd generation, flash mods too | Its disk, formatted for Windows | Yes |
| [SanDisk Sansa Clip+](guide/players/sansa-clip-plus.md) | Built-in memory and card | Yes |
| [SanDisk Sansa Clip Zip](guide/players/sansa-clip-zip.md) | Built-in memory and card | Yes |
| [HiFi Walker H2 / Surfans F20](guide/players/hifiwalker-h2.md) (also the AIGO Eros Q, Eros K and AGPTek H3) | Card | Yes |
| [Other Rockbox player](guide/players/rockbox-other.md) | Built-in memory and card | Yes, as a Rockbox player |

iPods on Apple's own firmware aren't supported; they sync with Finder.

### Android players

Take out the **microSD card and sync it in a card reader**: syncing over the
USB cable isn't supported yet, and QueueSync can't reach the player's
built-in storage. Each page lists the models it covers.

- [FiiO](guide/players/fiio-android.md)
- [HiBy](guide/players/hiby-android.md)
- [Sony Walkman](guide/players/sony-android.md)
- [Shanling](guide/players/shanling-android.md)
- [iBasso](guide/players/ibasso-android.md)
- [Astell & Kern](guide/players/astell-kern-android.md)
- [Cayin](guide/players/cayin-android.md)
- [Innioasis G3](guide/players/innioasis-g3.md)
- [Other Android player](guide/players/android-other.md)

## What each player can hold

This table is generated from the player definitions; a test keeps it in
step. Where a feature that's on rests on very thin evidence (one owner, one
review, one retailer, or song paths no one documents), the app says on that
tab of the player's page that it's untested.

A format a player can't play doesn't have to stay behind: QueueSync can
convert those songs on the way.

<!-- capability-table:start -->
| Player: firmware | Music | Playlists | Album covers | Audiobooks | Podcasts | Photos | Audio formats |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Shanling Q2**: Shanling (stock) | ✅ | ✅ same folder and format as Q2 Pod | ✅ after the library scan; slower than Q2 Pod | ❌ needs Q2 Pod | ❌ needs Q2 Pod | ❌ needs Q2 Pod | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Shanling Q2**: Q2 Pod | ✅ | ✅ confirmed on Q2 Pod 1.8.9 | ✅ Cover Flow and Library; book and show covers not yet checked | ✅ with chapters and your place | ✅ with your place | ✅ Library › Photos | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy R1**: HiBy (stock) | ✅ including ALAC and AAC | ✅ imported with Load playlist; confirmed on HiBy 1.6 | ✅ confirmed on HiBy 1.6 | 🔶 HiBy’s firmware notes: m4b support added in 1.4; listed with your music on HiBy 1.6; Power-off memory playback resumes the last song for the whole player, not yet checked on a device | ❌ HiBy doesn’t mention podcasts; needs Sonix | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy R1**: Sonix | ✅ including ALAC and AAC | ✅ imported; confirmed on Sonix 1.3.3 | ✅ album list and Now Playing | ✅ with your place | ✅ Streaming › Podcasts, with your place | ❌ no photo library | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **SanDisk Sansa Clip+**: Rockbox | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 relative .m3u8 from Rockbox’s source | ❌ no album art on its screen | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | ❌ no photo library | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **SanDisk Sansa Clip Zip**: Rockbox | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 relative .m3u8 from Rockbox’s source | 🔶 Now Playing, when the theme shows it | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **iPod (5th generation)**: Rockbox | ✅ in Files and Database | ✅ relative .m3u8 in Playlists | ✅ Now Playing, on the standard theme | ✅ with your place; turn on Automatic Resume | ✅ turn on Automatic Resume | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **iPod classic**: Rockbox | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 relative .m3u8 from Rockbox’s source | 🔶 Now Playing, when the theme shows it | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **iPod mini**: Rockbox | ✅ in Files and Database | ✅ relative .m3u8 in Playlists | ✅ Now Playing, on the standard theme | ✅ with your place; turn on Automatic Resume | 🔶 turn on Automatic Resume | ❌ no photo library | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiFi Walker H2 / Surfans F20**: HiFi Walker (stock) | 🔶 HiFi Walker’s H2 manual lists MP3, AAC, FLAC, WAV and AIFF, not ALAC; not yet checked on a device | ❌ only from the card’s root, path style unknown; off for now | ❌ needs a JPG named like each song, which QueueSync doesn’t write (HiFi Walker’s manual) | ❌ HiFi Walker’s and Surfans’ manuals say it plays audiobooks; Memory Play › Last Position keeps one place for the whole player; .m4b (Apple Books’ format) isn’t listed, so off until that’s settled | ❌ HiFi Walker doesn’t mention podcasts | ❌ no photo viewer in HiFi Walker’s manual | MP3, AAC, FLAC, WAV, AIFF |
| **HiFi Walker H2 / Surfans F20**: Rockbox | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 relative .m3u8 from Rockbox’s source | 🔶 Now Playing, when the theme shows it | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | 🔶 Rockbox’s image viewer, opened from Files; not yet checked on a device | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Innioasis Y1**: Innioasis (stock) | 🔶 Innioasis’s docs: MP3, M4A and FLAC with tags; WAV and AIF play but show no titles; ALAC not named; not yet checked on a device | ❓ has Import M3U; folder and format unknown | 🔶 embedded art only: the better-Y mod adds cover files, so stock has none | 🔶 in Audiobooks, with your place | 🔶 in Audiobooks, with your place; listed with the books | 🔶 Photo App, in Photos; not yet checked on a device | MP3, AAC, FLAC |
| **Innioasis Y2**: Innioasis (stock) | 🔶 Innioasis’s docs: MP3, M4A and FLAC with tags; WAV and AIF play but show no titles; ALAC not named; not yet checked on a device | ❓ has Import M3U; matches songs by file name | 🔶 embedded art only, from the launcher’s code; Innioasis says nothing on album art | 🔶 in Audiobooks, with your place and speed | 🔶 in Audiobooks, with your place; listed with the books | 🔶 Photo App, in Photos; not yet checked on a device | MP3, AAC, FLAC |
| **Snowsky Echo Mini**: Snowsky (stock) | 🔶 FiiO’s spec lists MP3, M4A, FLAC and WAV, not ALAC or AIFF; not yet checked on a device | ❓ reads M3U since V4.0.0; how to write them isn’t documented | 🔶 embedded art only: square JPEG, 500 or 600 px; turn on cover display in Music settings (FiiO) | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ no photo viewer in FiiO’s guide | MP3, AAC, FLAC, WAV |
| **Snowsky Echo**: Snowsky (stock) | 🔶 FiiO lists MP3, M4A, FLAC and WAV; AIFF not supported; not yet checked on a device | ❓ reads M3U since V2.0.0; how to write them isn’t documented | 🔶 embedded art only; shows with ID3v2.3 tags, not v2.4; FiiO: no PNG covers | ❌ not mentioned in Snowsky’s quick start or changelog (Reading is for text e-books) | ❌ not mentioned in Snowsky’s quick start or changelog | ❌ no photo viewer in FiiO’s guide | MP3, AAC, FLAC, WAV |
| **Snowsky Disc**: Snowsky (stock) | 🔶 FiiO’s spec lists all five, and FLAC; not yet checked on a device | ❓ reads M3U since V2.40; how to write them isn’t documented | 🔶 folder.jpg in each album folder; FiiO: embedded and external covers, JPG up to 1.35 MB; the file name is a sync app’s | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❌ not mentioned in Snowsky’s quick start, FAQ or changelog | ❓ not documented | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Snowsky Echo Nano**: Snowsky (stock) | 🔶 FiiO lists MP3, M4A, FLAC and WAV; AIFF not supported; not yet checked on a device | ❓ reads M3U since V2.0.0; how to write them isn’t documented | ❓ a 0.91-inch OLED; no source mentions album art | ❌ not mentioned in Snowsky’s quick start or FAQ | ❌ not mentioned in Snowsky’s quick start or FAQ | ❌ no photo viewer in FiiO’s guide | MP3, AAC, FLAC, WAV |
| **Shanling M0 Pro**: Shanling (stock) | 🔶 Shanling’s spec page lists all five, and FLAC; not yet checked on a device | 🔶 M3U in _explaylist_data, imported on the player; reviewers write A:\ paths | 🔶 embedded art shows (HiFi Oasis) | 🔶 Shanling’s V1.7 firmware notes: m4b support added; Resume Mode › Location keeps your place for the whole player; no audiobook view; not yet checked on a device | ❌ Shanling doesn’t mention podcasts | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Shanling M1 Plus**: Shanling (stock) | 🔶 Shanling’s spec page lists all five, and FLAC; not yet checked on a device | 🔶 M3U in _explaylist_data, imported on the player; reviewers write A:\ paths | 🔶 embedded art shows (HiFi Oasis); one owner says many ALAC files don’t show it | ❌ not mentioned in Shanling’s quick start or firmware notes | ❌ not mentioned in Shanling’s quick start or firmware notes | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy R3 II (2025)**: HiBy (stock) | 🔶 HiBy’s spec; not yet checked on a device | 🔶 HiBy’s X1600E FAQ: the R1’s format; not yet checked on a device | 🔶 HiBy’s guide: cover, front or folder pictures, or embedded | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ not mentioned in HiBy’s guide or firmware notes | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy R3 Pro II**: HiBy (stock) | 🔶 HiBy’s spec; not yet checked on a device | 🔶 HiBy’s X1600E FAQ: the R1’s format; not yet checked on a device | 🔶 HiBy’s guide: cover, front or folder pictures, or embedded | ❌ not mentioned in HiBy’s guide or firmware notes; needs Sonix | ❌ not mentioned in HiBy’s guide or firmware notes; needs Sonix | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy R3 Pro II**: Sonix | 🔶 Sonix’s feature list; not yet checked on this player | 🔶 Sonix’s source: M3U in playlist_data, imported on the player, at most 24 listed at a time; not yet checked on this player | 🔶 Sonix’s source: a picture inside the song first, then cover.jpg; not yet checked on this player | 🔶 Sonix’s feature list: in Audiobooks, with your place; not yet checked on this player | 🔶 Sonix’s feature list: in Podcast, under Streaming › Podcasts, with your place; not yet checked on this player | ❌ no photo library | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **TempoTec Variations V1**: TempoTec (stock) | 🔶 TempoTec’s format list has no ALAC; not yet checked on a device | 🔶 a review: M3U in playlist_data, relative paths, Load playlist; not yet checked on a device | 🔶 a review: art over 350 px may not show | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ no photo viewer | MP3, AAC, FLAC, WAV, AIFF |
| **TempoTec V3 Blaze**: TempoTec (stock) | 🔶 HiFi Oasis lists all five for the V3, which it replaced; TempoTec gives only DSD and PCM rates; not yet checked on a device | 🔶 V3 owners: M3U in playlist_data, Load playlist; the X1600E HiBy players’ format; not yet checked on a device | 🔶 a review: shows the cover (also as a screensaver); file rules from HiBy’s X1600E players | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ not mentioned on TempoTec’s pages; no manual published | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Hidizs AP80 Pro-X**: Hidizs (stock) | 🔶 HiFi Oasis and Kakaku list all five; Hidizs gives only DSD and PCM rates; not yet checked on a device | 🔶 Hidizs’s blog: M3U (not M3U8) in playlist_data; an owner: A:\ paths; not yet checked on a device | 🔶 an owner: cover.jpg in the album folder; shrink art that doesn’t show | ❌ not mentioned in Hidizs’s manual (its e-book reader is text only) | ❌ not mentioned in Hidizs’s manual | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Hidizs AP80 Pro Max**: Hidizs (stock) | 🔶 HiFi Oasis and a review list all five; Hidizs’s manual gives no formats; not yet checked on a device | 🔶 HiFi Oasis: M3U in playlist_data, paths relative to the playlist; not yet checked on a device | 🔶 reviews: shows the cover (also as a screensaver); file rules from HiBy’s X1600E players | ❌ not mentioned in Hidizs’s manual (its e-book reader is text only) | ❌ not mentioned in Hidizs’s manual | ❌ no photo viewer | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Surfans F28**: Surfans (stock) | 🔶 its manual lists MP3, AAC, M4A, FLAC, WAV and AIFF; ALAC isn’t named; not yet checked on a device | ❌ made, imported and exported on the player; its manual gives no file format | 🔶 its manual: shows a song’s own album art | ❌ not mentioned in Surfans’ manual (its e-books are text only) | ❌ not mentioned in Surfans’ manual | ❌ no photo viewer | MP3, AAC, FLAC, WAV, AIFF |
| **AiMoonsa B27**: AiMoonsa (stock) | 🔶 its manual lists MP3, WMA, APE, FLAC and WAV, “not M4A”; not yet checked on a device | ❌ only playlists made on the player; no M3U in its manual | ❓ its manual doesn’t mention album art | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in the maker’s manual | ❓ not set up yet: its screen size isn’t known | MP3, FLAC, WAV |
| **AGPTEK M3**: AGPTEK (stock) | 🔶 its manual lists MP3, WMA, OGG, APE, FLAC, WAV and AAC-LC (not said to be in M4A files); not yet checked on a device | ❌ only playlists made on the player; no M3U in its manual | ❓ its manual doesn’t mention album art | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in the maker’s manual | ❓ not set up yet: its screen size isn’t known | MP3, FLAC, WAV |
| **Ruizu X02**: Ruizu (stock) | 🔶 its manual lists MP3, WAV, APE, WMA and FLAC; not yet checked on a device | ❌ only playlists made on the player; no M3U in its manual | ❓ its manual doesn’t mention album art | ❌ not mentioned in the maker’s manual (bookmarks only by hand) | ❌ not mentioned in the maker’s manual | ❓ not set up yet: its screen size isn’t known | MP3, FLAC, WAV |
| **Fosi Audio DAP Neo**: Fosi (stock) | 🔶 Fosi lists MP3, FLAC, WAV, M4A, APE and DSD, not ALAC or AIFF; FLAC blocks over 4,608 samples don’t play; not yet checked on a device | ❌ reads no playlist files: four lists made on the player (firmware study; Fosi’s guide) | 🔶 Fosi: album artwork shown by default; art inside the songs (firmware study); size limit unknown, so 500 px | ❌ not mentioned in Fosi’s manual (its e-book screen is text only) | ❌ not mentioned in Fosi’s manual | ❌ no photo viewer in Fosi’s guide | MP3, AAC, FLAC, WAV |
| **Sony Walkman**: Sony (stock) | 🔶 Sony’s guides list all six; files of 4 GB or more don’t play; not yet checked on a device | 🔶 inside MUSIC, paths from there: a WM1A owner’s report; Sony’s guides say M3U but not where; not yet checked on a device | 🔶 covers inside the songs (Sony’s support pages, JPEG only); Sony’s folder picture, named after the album’s folder, isn’t written; not yet checked on a device | ❌ not mentioned in Sony’s Help Guides | ❌ not mentioned on the player in Sony’s Help Guides (only for its computer software) | ❌ no photo viewer in Sony’s guides | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Sony Walkman E390 series**: Sony (stock) | 🔶 Sony’s guide lists MP3, AAC and WAV (WAV at 44.1 kHz, 16-bit only), not FLAC, Apple Lossless or AIFF; not yet checked on a device | ❓ plays playlists made by Sony’s apps, but Sony’s guide doesn’t name the file format or where the files go | 🔶 Sony’s guide says covers may not show for songs copied with the Finder and to add the art in iTunes or Music Center; QueueSync puts it inside each song; size limit unknown, so 500 px; not yet checked on a device | ❌ not mentioned in Sony’s Help Guide | ❌ not mentioned on the player in Sony’s Help Guide (only for its computer software) | 🔶 in PICTURE, shown landscape (Sony’s guide); not yet checked on a device | MP3, AAC, WAV |
| **Cowon Plenue D2**: Cowon (stock) | 🔶 Cowon’s manual lists MP3, ALAC, FLAC, WAV and AIFF, not AAC; a review, an owner and a retailer say AAC plays; not yet checked on a device | ❓ Cowon calls its M3U support partial and unofficial: songs in the playlist’s own folder, by owners’ reports | 🔶 Cowon doesn’t document covers; owners say art inside the songs shows, and keep it to 800 px and 500 KB; 500 px; not yet checked on a device | ❌ not mentioned in Cowon’s manual | ❌ not mentioned in Cowon’s manual | ❌ no picture viewer in Cowon’s manual | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **SanDisk Clip Sport Plus**: SanDisk (stock) | 🔶 SanDisk’s file-type article lists MP3, AAC (files up to 15 minutes), 16-bit FLAC and WAV, not Apple Lossless or AIFF; seen only as a search snippet; not yet checked on a device | ❓ SanDisk says .m3u files must sit beside their songs; owners report looser rules | 🔶 SanDisk’s manual: art up to 480 × 480 and 450 KB; QueueSync puts a 400 px cover inside each song; not yet checked on a device | 🔶 in Audiobooks, with your place in each file (SanDisk’s manual); AAC files over about 15 minutes may not play | 🔶 in Podcasts, with your place in each episode (SanDisk’s manual) | ❌ no photo viewer in SanDisk’s manual | MP3, AAC, FLAC, WAV |
| **SanDisk Clip Sport**: SanDisk (stock) | 🔶 SanDisk’s manual lists MP3, AAC and FLAC (and WMA, Ogg), not WAV, Apple Lossless or AIFF; not yet checked on a device | ❓ SanDisk says .m3u files must sit beside their songs; owners report looser rules | 🔶 SanDisk’s manual: art up to 480 × 480 and 450 KB; an owner saw 480 px art hang it, so QueueSync uses 400 px inside each song; not yet checked on a device | ❌ SanDisk’s manual: Books plays only Audible audiobooks, from the Audible folder | 🔶 in Podcasts, with your place in each episode (SanDisk’s manual and owners); not yet checked on a device | ❌ no photo viewer in SanDisk’s manual | MP3, AAC, FLAC |
| **SanDisk Clip Jam**: SanDisk (stock) | 🔶 SanDisk’s manual lists MP3 and AAC (and WMA), not FLAC, WAV, Apple Lossless or AIFF; not yet checked on a device | ❓ SanDisk says .m3u files must sit beside their songs; an owner uses a Playlist folder instead | ❓ the pages of SanDisk’s manual that could be read don’t mention album art | ❌ SanDisk’s manual: the Audiobooks menu plays only Audible books, from the Audible folder | 🔶 SanDisk’s manual: Books › Podcasts lists episodes newest first and saves your place in a .pos file; owners say it doesn’t keep their place; the folder name comes from the other Clips; not yet checked on a device | ❌ no photo viewer in SanDisk’s manual | MP3, AAC |
| **Lotoo PAW 6000**: Lotoo (stock) | 🔶 Lotoo’s manuals for its touch players list WAV, MP3, FLAC, APE, Ogg, M4A and AAC, not Apple Lossless or AIFF; not yet checked on a device | ❓ Lotoo’s manual describes only playlists made on the player; M3U support rests on one owner’s report | 🔶 Lotoo’s manual: the playback screen shows the album cover; reviews say art inside the songs shows; size limit not documented, 500 px; not yet checked on a device | ❌ not mentioned in Lotoo’s manuals | ❌ not mentioned in Lotoo’s manual | ❌ no picture viewer in Lotoo’s manual | MP3, AAC, FLAC, WAV |
| **Lotoo PAW GT2**: Lotoo (stock) | 🔶 Lotoo’s GT2, Gold Touch Titanium and Mjolnir lists: WAV, MP3, FLAC, APE, Ogg, M4A and AAC, not Apple Lossless or AIFF; not yet checked on a device | ❌ Lotoo’s manuals describe only playlists made on the player; no M3U support found | 🔶 Lotoo’s manuals: the playback screen shows the album cover; size limit not documented, 500 px; not yet checked on a device | ❌ not mentioned in Lotoo’s manuals | ❌ not mentioned in Lotoo’s manuals | ❌ no picture viewer in Lotoo’s manuals | MP3, AAC, FLAC, WAV |
| **Lotoo PAW Pico**: Lotoo (stock) | 🔶 Lotoo’s manual lists MP3, AAC (M4A), Apple Lossless, FLAC, WAV and AIFF, among others; not yet checked on a device | ❓ nothing on playlist files in Lotoo’s manual | ❌ the PAW Pico has no screen (Lotoo’s manual), so there are no covers to show | ❌ not mentioned in Lotoo’s manual | ❌ not mentioned in Lotoo’s manual | ❌ no screen (Lotoo’s manual) | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Shokz OpenSwim Pro**: Shokz (stock) | 🔶 Shokz lists MP3, FLAC, WAV, AAC, M4A, APE and WMA; its manual: FLAC and WAV up to 24-bit and 96 kHz, AAC and M4A up to 48 kHz; not Apple Lossless or AIFF; not yet checked on a device | ❓ nothing on playlist files from Shokz; its “playlists” are switched in the Shokz app or with the buttons | ❌ the OpenSwim Pro has no screen, so there are no covers to show | 🔶 Shokz’s manual says to copy audiobooks on like music, and its storage guide suggests an audiobooks folder; no place kept per book is described; not yet checked on a device | 🔶 Shokz’s storage guide suggests a podcasts folder; no podcast section or place kept per episode is described; not yet checked on a device | ❌ no screen | MP3, AAC, FLAC, WAV |
| **HumanWare Victor Reader Stream 3**: HumanWare (stock) | 🔶 HumanWare’s guide lists AAC (.m4a, .m4b), FLAC, MP3, Ogg Vorbis, Opus and WAV, not Apple Lossless or AIFF; folders and files play in alphabetical order; not yet checked on a device | 🔶 HumanWare’s Stream 3 guide: a text file of songs in the root of $VRMusic, format not named; its Stream 2 guide says M3U only; not yet checked on a device | ❌ the Stream 3 speaks and has no screen, so there are no covers to show | 🔶 HumanWare’s guide: Other Books, one subfolder per book, with your place and bookmarks kept for each book; .m4b plays; chapters not mentioned; not yet checked on a device | 🔶 HumanWare’s guide: Saved Podcasts, one folder per show, each episode a book with your place and bookmarks; not yet checked on a device | ❌ no screen | MP3, AAC, FLAC, WAV |
| **Mechen M30**: Mechen (stock) | 🔶 Mechen’s manual lists MP3, FLAC, WAV and AIFF among others; AAC plays in mono only; Apple Lossless isn’t listed; not yet checked on a device | ❌ reads no playlist files: three lists made on the player (Mechen’s manual) | 🔶 Mechen’s manual: a small cover from inside each song, JPEG only, at most 640 × 640; not yet checked on a device | ❌ Mechen’s manual: audiobooks can be copied on and play, and it resumes after power off; no bookmarks; .m4b (Apple Books’ format) isn’t listed and AAC plays in mono only, so off until that’s settled | ❌ not mentioned in Mechen’s manual | ❌ Mechen’s manual: no pictures | MP3, FLAC, WAV, AIFF |
| **FiiO Android player**: FiiO (Android) | 🔶 FiiO’s M27 spec lists all five; the M25, M33 R2R and DT11 specs all but AAC (“MP3, OGG, WMA, etc.”); the JM21, M21 and M23 pages give no list; not yet checked on a device | 🔶 FiiO’s FAQ for the JM21 and M21: .m3u at the top of the card, opened from Folder; not yet checked on a device | 🔶 FiiO Music can use an image in the song’s folder (FiiO’s app notes); not yet checked on a device | ❌ not mentioned in FiiO’s manuals or FiiO Music’s release notes | ❌ not mentioned in FiiO’s manuals or FiiO Music’s release notes | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **HiBy Android player**: HiBy (Android) | 🔶 HiBy’s specs list all five; HiBy Music skips songs under a minute unless you turn that off; not yet checked on a device | 🔶 HiBy Music imports .m3u; relative paths from the top of the card, as owners report; not yet checked on a device | 🔶 cover.jpg in HiBy Music’s guide; not yet checked on a device | ❌ not mentioned in HiBy’s guide to HiBy Music | ❌ not mentioned in HiBy’s guide to HiBy Music | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Sony Android Walkman**: Sony (Android) | 🔶 Sony’s guides list all five; files of 4 GB or more don’t play; not yet checked on a device | 🔶 inside Music, paths from there: one app maker’s test on an NW-A300’s card; owners report the same on internal memory; not yet checked on a device | 🔶 Sony’s guides say JPEG and PNG covers show; inside the songs, from support pages for older Walkmans; not yet checked on a device | ❌ not mentioned in Sony’s Help Guides | ❌ not mentioned in Sony’s Help Guides | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Shanling Android player**: Shanling (Android) | 🔶 formats Android itself plays, plus AIFF from a review; Shanling doesn’t list Apple Lossless; not yet checked on a device | 🔶 an M6 owner’s relative .m3u from the card; other models unknown; not yet checked on a device | 🔶 a review’s imported songs showed their covers; cover.jpg unknown; not yet checked on a device | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ not set up yet | MP3, AAC, FLAC, WAV, AIFF |
| **iBasso Android player**: iBasso (Android) | 🔶 iBasso’s manuals list all six formats; not yet checked on a device | 🔶 iBasso documents .m3u but not its paths; a DX180 review saw relative ones list songs twice; not yet checked on a device | 🔶 a DX320 review saw embedded covers; owners disagree on cover.jpg; not yet checked on a device | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Astell & Kern Android player**: Astell & Kern (Android) | 🔶 Astell & Kern’s manuals list all six formats; not yet checked on a device | ❓ not documented; owners disagree on the folder and the song paths | 🔶 bliss’s guide says embedded covers show, but not in WAV or AIFF; not yet checked on a device | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Cayin Android player**: Cayin (Android) | 🔶 Cayin’s N7 table lists all six; the guides of the models named say only “all popular” formats; not yet checked on a device | ❓ not documented; one owner of an older model put .m3u files at the top of the card | 🔶 Cayin’s manuals show album art in Cayin Music but don’t say where it comes from; not yet checked on a device | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ not set up yet | MP3, AAC, ALAC, FLAC, WAV, AIFF |
| **Innioasis G3**: Innioasis (Android) | 🔶 Innioasis’s manual lists MP3, M4A, AAC, FLAC and WAV, not Apple Lossless or AIFF; not yet checked on a device | 🔶 Innioasis documents importing .m3u, not how song paths are written; relative paths not yet checked on a device | 🔶 Innioasis’s manual has an album cover setting but doesn’t say where covers come from; not yet checked on a device | ❓ no mention found from the maker | ❓ no mention found from the maker | 🔶 Gallery app, albums by folder (Innioasis’s manual); screen size 480 × 800 from a retailer’s G1 listing; not yet checked on a device | MP3, AAC, FLAC, WAV |
| **Other Android player**: Android | 🔶 formats Android itself plays; not yet checked on a device | 🔶 relative .m3u, imported in the music app; some apps can’t | 🔶 cover.jpg; depends on the music app | ❓ no mention found from the maker | ❓ no mention found from the maker | ❓ not set up yet | MP3, AAC, FLAC, WAV |
| **Other Rockbox player**: Rockbox | 🔶 Rockbox’s codecs; not yet checked on a device | 🔶 relative .m3u8 from Rockbox’s source | 🔶 Now Playing, when the theme shows it | 🔶 turn on Automatic Resume | 🔶 turn on Automatic Resume | ❌ no photo library | MP3, AAC, ALAC, FLAC, WAV, AIFF |

✅ checked on a player · 🔶 on, from documentation or user reports; not yet checked on a player · ❓ off: might work, not tried · ❌ not supported
<!-- capability-table:end -->

On the Shanling Q2, audiobooks, podcasts and photos need **Q2 Pod 1.3.0 or
later** (the latest is recommended): 1.3.0 is the first release that keeps
podcast episodes out of the music albums and artists.

## Firmware or a player that isn't listed

**Another firmware:** pick **Other or modified firmware…** when you set up
the player and say what it's based on: one of the player's listed firmwares,
Rockbox, or **Not sure** (music only). QueueSync starts a custom player from
those settings, and you change only what your firmware does differently.

**Another player:** the custom player wizard (**Player › New Custom
Player…**) walks you through adding it, and works with most players that show
up on your Mac as a drive. Start from scratch or from a copy of a player
QueueSync knows. See
[A player QueueSync doesn't know](USER_GUIDE.md#a-player-queuesync-doesnt-know)
in the User Guide.

## Installing firmware

QueueSync installs firmware on two players, and only when you ask:

- **Q2 Pod (Shanling Q2):** installs the latest GitHub release
  (checksum-verified) and tells you when a new one is out.
- **Shanling's firmware (Shanling Q2):** installs a file you download from
  Shanling's page, or the copy saved on your Mac; no update checks
  (Shanling's page can change at any time).
- **Sonix (HiBy R1):** installs the latest GitHub release
  (checksum-verified). No update notices: Sonix updates itself over Wi‑Fi.
- **HiBy's firmware (HiBy R1):** downloads stock 1.6 from a community copy
  on GitHub (HiBy offers no download), accepted only with its known
  checksum, and installs the copy saved on your Mac.

Sonix on the HiBy R3 Pro II is yours to install, from
[its own page](https://github.com/Tartarus6/sonix-player#install), and so is
Rockbox on the HiFi Walker H2 / Surfans F20, from
[its own page](https://www.rockbox.org/wiki/AIGOErosQK). The tabs that need
them link there.

## Where the facts come from

Each player's facts live in its definition, one file per player in
[`PlayerDefinitions/`](../PlayerDefinitions), with its sources. The research
behind each one is in [`docs/research/`](research), what's been checked on a
real player and what's left is in [DEVICE_CHECKS.md](DEVICE_CHECKS.md), and
[PLAYERS.md](PLAYERS.md) explains the design.
