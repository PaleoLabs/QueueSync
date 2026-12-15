# Budget Android music players (HiFi Walker, Surfans, Innioasis and look-alikes): research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (Android card basics, MediaStore, .nomedia, Poweramp/UAPP behaviour); that is not repeated here.

Labels: **<Maker>** (maker's own page/manual), **Users** (reviews, retailer pages, forums), **Source code**, **Unknown**.

**Section 12 (2026-12-11) read the makers' manuals and replaces much of what follows.**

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

## 12. Re-check, 2026-12-11 (makers' manuals)

**Manuals read:** Surfans F20 Pro and F20 Pro+ (surfans.net), HiFi Walker G7
and G7 Pro (hifiwalker.com download page), AGPTEK T08X (images.agptek.us)
and Innioasis G3. The G3 manual is gone from support.innioasis.com; an
archived copy (March 2025) was read in full. Innioasis's web help for the G3
is copied from other models (its specs say "Innioasis Y2", its Mac page "USB
storage mode, not MTP"): only the manual counts. No maker manual was found for
the Mechen X55, Ruizu's Android players or the Innioasis G1, G5 and Q8.

**Decision:** only the **Innioasis G3** gets a definition (`innioasis.g3`):
it's the one clearly popular model (Amazon mirrors, search summaries only:
3,095 reviews, #3 in MP3 & MP4 Players; the T08X has 208, the G7 45, the F20
Pro+ 36 on Surfans's own site) and its manual documents scanning and playlist
import. The others are named on the Other Android player page.

- **G3:** "an MTP device named "G3"" (p5); Mac owners are told to use
  OpenMTP. Formats (p68): "MP3, WAV, FLAC, APE, OGG, M4A, AAC, WMA, MP2"; no
  Apple Lossless or AIFF. Card: 2 TB (p4) and 1 TB (p68). Android version not
  stated (apps up to Android 8.1, p60). Scan: "It is recommended to perform a
  Music Scan after each music transfer" (p8); "music scan >> scan all" (p14).
  No required music folder (§5's `Music` was wrong: "the target folder").
  Playlists (p13): "Import playlist" in the Playlist list; exported M3U files
  need paths that "match the correct paths on the device"; the path style
  isn't given, so relative is the first device check. Covers: an "Album cover
  display" setting (p9), not the source. Resume: "Resume play from last
  position" (p9), the last song only, so audiobooks stay off.
- **Surfans F20 Pro+ / F20 Pro:** Android 12; app "Surfans HiFi Player"
  (Pro+ p13); formats "MP3, WAV, APE, FLAC, AAC, ALAC, DSF, DFF, DTS, ISO"
  (no AIFF); card 1 TB (Pro+) or 512 GB (Pro). "Transfer files" on USB.
  Surfans's FAQ: "macOS may not be able to transfer files directly ... We
  recommend using a Windows PC or a card reader." No scan menu or playlist
  import in the manuals. Only the Pro+ is still sold ($149.99).
- **HiFi Walker G7 / G7 Pro:** Android 13 (G7 Pro manual); formats "MP3,
  OGG, FLAC, AAC, WAV, WMA, APE"; G7 card "maximum expansion of 128GB", G7
  Pro no maximum given. Mac: Android File Transfer (MTP). Music app not
  named; no scan or playlist steps. $87.20 and $104 on 2026-12-11.
- **AGPTEK T08X:** Android 14 (32-bit); formats "MP3, FLAC, AAC, WAV, WMA,
  APE"; card 1 TB; FAQ: "Only FAT32 format supported". Stock AOSP-style Music
  app, same wording as the F20 Pro+'s: probably one maker behind both.
- **Rebadges:** a Timmkoo-named page on innioasis.com describes the
  "INNIOASIS Q8". G1, G3, G5 and Q8 share one manual template.

Sources: https://surfans.net/pages/manual,
https://hifiwalker.com/pages/download,
https://images.agptek.us/User%20Manual/APMPT08X_User%20Manual(Quick_Start_in_English_German_French_Italian_Spanish_Japanese).pdf,
https://web.archive.org/web/20250318143837id_/https://support.innioasis.com/download/user_manual/G3_Manual-English.pdf,
https://www.innioasis.com/products/innioasis-g3-mp3-player.

## 13. G3 photos and screen size, 2026-12-15

For "Photos on Android players with a gallery" (#187), narrowed to the G3
on 2026-12-15 (the G7 is below the popularity bar, see §12).

- **Gallery (Innioasis manual, pp23–27):** a Gallery app with an albums
  window ("Know the Albums Management Window", p23); photo details show
  "width, Height, Size, Path, Create time" (p27). Formats JPEG, BMP and GIF
  (from the 2026-12-12 research for #187). Android indexes `Pictures/` as
  images (`ANDROID_GENERAL.md`). That the G3's Gallery shows each folder as
  an album is how Android galleries usually work, not stated in the manual.
- **Screen size in pixels: not settled.** The manual gives "4.0 inch" (p68)
  and no pixels. Innioasis's product pages couldn't be read (HTTP 429 on
  four tries). **Retailer:** Newegg's listing for the **G1** (same manual
  template) says "supporting 480x800 pixel HD video playback". **Blog:**
  techreviewed.blog (G1 vs G3) gives 480 × 800 for both, with no source.
  Retailers' "720p and 1080p" is video playback, not the screen.
- **Decision (the maintainer, 2026-12-15):** use 480 × 800 (portrait), with
  an app note that the screen size and photos are untested.

Sources: https://www.manualslib.com/manual/3658261/Innioasis-G3.html,
https://www.newegg.com/innioasis-g1/p/0G7-056F-001P5,
https://techreviewed.blog/innioasis-mp3-player-g1-vs-g3/.
