# Budget Android music players (HiFi Walker, Surfans, Innioasis and look-alikes): research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (Android card basics, MediaStore, .nomedia, Poweramp/UAPP behaviour); that is not repeated here.

Labels: **<Maker>** (maker's own page/manual), **Users** (reviews, retailer pages, forums), **Source code**, **Unknown**.

Coverage was thin. Search found mostly retailer listings and maker marketing. No Reddit thread, USB dump or best-seller rank was readable. HiFi Walker's product page returned HTTP 429. The Innioasis PDF link moved and then 404'd (only the first search snippet of it was usable). Treat everything as leads. Nothing here was checked on a real device.

## 1. The models in brief

| Model | Platform | Internal | Card | Price | Sold now? |
|---|---|---|---|---|---|
| Surfans F28 | **Not Android: HiBy OS** (customised), Ingenic X1000E | none | microSD to 512 GB | $179.99 | Yes (reviews 2025) |
| Surfans F20 Pro / Pro+ | Android 12, MediaTek Helio P22 | 32 GB | microSD to 1 TB | $149.99 | Yes (Pro+ is the successor) |
| HiFi Walker G7 / G7 Pro | Android 13 (G7) | 144 GB shown on one listing (16 GB + 128 GB card is the other reading) | microSD slot; max not stated | about $70 | Yes (Walmart, Newegg, Best Buy CA listings) |
| Innioasis G1 / G3 / G5 / Q8 | Android (version not stated) | 32 GB (G3) | microSD; G3 manual says 2 TB, retailers say 1 TB | G3 about $100 (not stated) | Yes (listed on Innioasis site) |
| AGPTEK T08X, T06S, Ruizu Android, Mechen X55, Timmkoo Q8 | Android 10 to 14 (per listing) | 16 to 32 GB | microSD to 512 GB or 1 TB | $50 to $120 | Yes (listings) |

**Popularity: Unknown.** No sales figures, review counts or r/DigitalAudioPlayer threads were found for any of these. **Users** (Reddit threads seen in search snippets) say Android DAPs are liked for Spotify plus local files but opinion is mixed. The HiFi Walker H2 (maker's own blog) is said to come up in budget threads; that claim is not independent.

## Surfans F28 manual (read 2026-12-09)

Surfans's **F28 User Manual** (135-page PDF, several languages, dated
2025-10-22; linked from https://surfans.net/pages/manual):

- **USB:** *System settings → USB Mode*: charging only, data (Storage) or
  DAC. "Storage mode and PC connection can transfer data."
- **Card:** "TF Card ≤ 512GB"; no built-in music memory named.
- **Library:** *Scan Mode*: **Automatic** scans "all the songs in the
  memory card" when first turned on, when a card goes in, or when "the
  connection with the computer is disconnected"; **Manual** needs *scan
  songs (update database)* from the home screen. No Music folder needed.
- **Formats** (spec table): APE, WAV, WMA, FLAC, DSF, DFF, "Aiff, M4A,
  AAC, OGG, MP2/MP3". ALAC isn't named; "M4A" beside "AAC" suggests it.
- **Playlists:** made on the player; *My playlist* can import and export
  them. No file format, folder or path form given.
- **Covers:** only embedded art is mentioned ("only when the song has an
  album art").
- **Resume:** *Breakpoint memory playback* (Disabled, Track, Position)
  resumes the last song only: no per-book place, so audiobooks stay off.
- **Firmware and version:** a firmware package on the card, then
  *Firmware upgrade*; *About* shows the software version. No firmware is
  posted for the F28 on Surfans's manual page.
- The manual never says HiBy OS (only HiByLink); the X1000E is from
  reviews. Surfans's homepage showed the F28 as "Sold out" at $179.99.

## 2. Surfans F28 is NOT Android

- **Users (HiFi Oasis review):** it runs HiBy OS tuned by Surfans, on an **Ingenic X1000E** with 64 MB RAM, dual ESS ES9018K2M DACs, Bluetooth 5.2. No internal storage; the microSD slot (bottom edge, beside USB-C) takes up to 512 GB; a 64 GB card ships in the box.
- This is the HiBy R1/Q2 family of firmware, not Android. It should share a definition with the HiBy OS players, not with Android. Compare `HIBY_R1.md`.
- **USB (Users):** on Windows it shows as an external drive that gives access to the card. The review does not mention MTP. **Unknown** on a Mac. USB IDs, strings, disk strings, file system and partition layout: **Unknown**.
- **Library (Users):** the Music app caps the library at **50,000 tracks**; the file browser has no such cap. New files need "Update database". Views: All, Recent, Albums, Artists, Genres.
- **Playlists (Users):** M3U files go in a **`playlist_data`** folder at the card root. Paths may be relative or `a:\` style. Load via My music > My song list > Load playlist. The device can also save its own playlists as M3U. Encoding, BOM and line endings: **Unknown**.
- **Art (Users):** shown on the main screen, Now Playing and list thumbnails. Thumbnails are slow and the cache is lost at power-off. Sizes and file names: **Unknown**.
- Audiobooks, podcasts, video, photos, lyrics, firmware dates: **Unknown**. Surfans publishes a newer build that fixed a charging-screen bug (**Users**).
- Check this one against a real card: a HiBy OS device writes its own layout, and the Android rules in `ANDROID_GENERAL.md` do not apply.

## 3. Surfans F20 Pro and F20 Pro+ (Android 12)

- **Users (HiFi Oasis):** Android 12, MediaTek Helio P22 (8x Cortex-A53), 4 GB RAM (some listings say 3 GB), 32 GB with about 20 GB free, microSD up to 1 TB, Wi-Fi 5, Bluetooth 5.0 with LDAC, 3.5 mm and 4.4 mm balanced outputs. $149.99. The Pro+ has a better screen and ships with Spotify and Tidal.
- **USB (Users):** USB-C 2.0. The page says a PC can reach both internal storage and the card but does not say MTP. Android normally means MTP (see general note). **Unknown** whether a mass-storage mode exists.
- **Stock app (Users):** "Surfans HiFi Player", called very limited. It **cannot import playlists**. The reviewer recommends UAPP or Poweramp, which read M3U.
- Art, audiobooks, video, photos: **Unknown**.

## 4. HiFi Walker G7 and G7 Pro (Android 13)

- **Maker:** Android 13, 3 GB RAM, microSD slot, 128 GB TF card in the box, built-in camera, formats listed as MP3, WAV, APE, FLAC, AAC. Review pages from the maker give $69.99. The G7 Pro is said to have 32 GB internal and a card up to 128 GB; listings disagree with each other.
- **Users:** one G7 Pro owner reports 16 GB internal plus 115 GB on the card.
- Stock music app, playlists, art, audiobooks, USB mode (MTP or not), video: **Unknown**. The maker's page calls USB "a reliable and universal option", which says nothing.
- An AliExpress guide claims the firmware bypasses Android resampling. Not verified, not relevant to sync.

## 5. Innioasis G1, G3 (and G5, Q8)

- **Innioasis (manual, via search snippet):** the G3 connects to Windows as an **MTP** device named "G3". On macOS the manual says to use an MTP app, and it names **OpenMTP**. Files go in a `Music` folder on internal storage or the card. This matches the "card reader needed" premise of #69. One third-party page says "removable drive"; the maker's text wins.
- **Specs (Users, retailers):** 4-inch touchscreen (1080p listed), 8-core CPU, 2 GB RAM, 32 GB internal, a 128 GB card often in the box, Wi-Fi dual band, Bluetooth 4.2. The G3 card slot: 2 TB (**Innioasis**) vs 1 TB (retailers).
- **Android version: Unknown** (a blogger says "latest" with no number).
- **Stock apps (Users, one blog):** the G3 runs Amazon Music and has Audible preinstalled. It lists all albums on the card after Amazon sign-in, sortable by name, artist or recent. Some art is wrong but fixable. On inserting a card it asks to set up or eject it. The G1 is described as music, audiobooks and e-books only, with **no app installs**, and no Hi-Res support (retailer listing).
- Playlists, art file names, audiobook position, video, photos: **Unknown**.
- Innioasis also sells Y1, Y2, Q3, Q5 (Bluetooth players, not Android), R1/SR1/PR1 voice recorders, KK01 earbuds (**Innioasis** site). The Y1 is a separate line (iPod-like) and not covered here.

## 6. Look-alikes (AGPTEK, Ruizu, Mechen, Timmkoo)

- Generic Android 10 to 14 players with Wi-Fi, Bluetooth, Spotify via Google Play or preloaded apps (**Users**, listings). Examples: AGPTEK T08X (Android 14, 64 GB card, up to 1 TB per listing; one buyer says 512 GB cards worked and it warms up charging), AGPTEK T06S (5 MP camera), Mechen X55 (Android 10, 3 GB RAM, 32 GB), Ruizu Android player (about 83 GB, Spotify/Pandora/Amazon Music preloaded), Timmkoo Q8 (kids' Android, Spotify and Audible; one unconfirmed source).
- Many of these are rebadges of the same Chinese ODM boards, so one Android definition should cover them. **Unknown:** whether stock apps are the plain AOSP Music app, Amazon Music, or a maker app.
- No MTP/mass-storage, playlist or art data found for any of them.

## 7. Connecting to a Mac (all)

- Android models: MTP only, as far as shown (**Innioasis** confirms for G3). No Mac volume appears. Mac needs OpenMTP or similar. QueueSync needs the **card in a reader**.
- USB vendor/product IDs, manufacturer/product/serial strings and SCSI strings for every model: **Unknown**. Irrelevant for the Android models since they will not mount as a disk. For the F28 they would matter and are **Unknown**.
- Card file system: Android players take FAT32 and exFAT; exact format the players make, partition layout, volume name: **Unknown**.

## 8. Folder layout, music, playlists, art, other (per model)

- Android models: use the base in `ANDROID_GENERAL.md` (`Music/`, `Audiobooks/`, `Movies/`, `Pictures/`). Maker's own folder tweaks: **Unknown**. G3 manual says `Music`.
- Formats (**Maker**, G7): MP3, WAV, APE, FLAC, AAC. ALAC and AIFF from Apple Music: **Unknown** for all.
- Playlists: F20 stock app cannot import them; F28 reads `playlist_data/*.m3u`; all others **Unknown**. Third-party apps (UAPP, Poweramp) see `ANDROID_GENERAL.md`.
- Audiobooks, podcasts, video, photos, lyrics, play counts, gapless: **Unknown** except: G3 has Audible and an e-book mode claim for G1; G7 has a camera.
- Firmware: no version lists or update routes found. Android models are probably updated by OTA or vendor, **Unknown**. No Rockbox or custom firmware known.

## 9. What this means for QueueSync

- Treat these as one "generic Android card" definition. Recognise them as in `ANDROID_GENERAL.md` and ask the owner for the model.
- Do **not** group the Surfans F28 with them. It is HiBy OS: use or extend the HiBy definition, with `playlist_data` as its playlist folder (relative M3U).
- For Android models, ship playlists as relative `.m3u`, but warn that the Surfans F20 stock app and many others will not import them; tell owners to install UAPP or Poweramp and import by hand.
- The 50,000-track F28 library cap is worth a warning.
- Do not promise video or photo sync here; formats and folders are unknown.

## 10. Device checklist

- [ ] F28: USB IDs, strings, disk strings, mass storage or MTP on a Mac, card file system and partition table, volume name.
- [ ] F28: a card layout after the device runs (folders, hidden files, database files).
- [ ] F28: does it read relative paths in `playlist_data`? Encoding, BOM, line endings, `.m3u8`.
- [ ] F28: art size and file name rules; M4A/ALAC/AIFF support.
- [ ] F20 Pro: does USB offer mass storage as well as MTP? Does the card keep `Android/` and `LOST.DIR`?
- [ ] G7: Android version on shipped units, stock app, USB mode, card max, playlist support.
- [ ] G3/G1: Android version, stock player (Amazon Music vs a local player), local playlists, `.m4b`.
- [ ] AGPTEK/Ruizu/Mechen/Timmkoo: which stock app, MTP or not.
- [ ] Real popularity (Amazon rank, review counts, subreddit threads) for each.

## 11. Sources

https://www.hifioasis.com/reviews/surfans-f28-review/
https://www.hifioasis.com/reviews/surfans-f20-pro-review/
https://www.soundguys.com/surfans-f20-pro-plus-review-163957/
https://www.audiophile-heaven.com/2025/08/surfans-f28-music-player-dap-review-purity-of-the-hifi-portable.html
https://hifiwalker.com/blogs/reviews/review-hifi-walker-g7-android-mp3-player
https://hifiwalker.com/products/hifi-walker-g7pro-android-player
https://life-of-tech.blogspot.com/2025/12/innioasis-g3-mp3-player.html
https://support.innioasis.com/download/user_manual/G3_Manual-English.pdf
https://manuals.plus/asin/B0FQJ63TMR
https://www.newegg.com/p/0G7-056F-003P1
https://www.newegg.com/mechen-x55/p/0G7-056F-002J3
https://www.desertcart.sn/products/755282161-agptek-96gb-mp3-player-with-bluetooth-and-wifi-t08x-4
https://hifiwalker.com/blogs/dap-reviews-comparisons/best-reddit-mp3-players
https://reddit.sudovanilla.org/r/DigitalAudioPlayer/top
