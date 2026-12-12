# Sony Android Walkmans: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (MediaStore, `.nomedia`, adopted storage, folder flags): this note covers only what is Sony-specific. Older non-Android Walkmans (NW-A45/A55/WM1A/WM1Z, mass storage) are in `SONY_WALKMAN.md`.

Models: NW-A100 series (A105), NW-A300 series (A306/A307), NW-ZX500 series (ZX505/ZX507), NW-ZX700 series (ZX707), NW-WM1AM2 / NW-WM1ZM2. Labels: **Sony** (helpguide.sony.net, Sony product/support pages), **Users**, **Unknown**. Help Guide facts were read from the NW-ZX500 guide and the 130405 / WM1AM2 guides (same "Music player" app); the A306 guide was seen only through search summaries. Sony says its guides differ slightly per model.

## 1. The players in one paragraph

Sony's Android Walkmans run Android with a Sony skin and Sony's own "Music player" app (the brief calls it W.music; the guides call it "Music player"). Google Play is there, so streaming apps and Poweramp work. Each has internal memory plus one microSD slot (microSD/SDHC/SDXC per **Sony**; the ZX500 guide gives no max size).

| Model | Android | Internal | Released | Launch price | Status |
|---|---|---|---|---|---|
| NW-A105 | 9 (**Sony** spec sheet) | 16 GB | 2019 | about US$350 (HiFi Oasis, not Sony) | Retailers list it as no longer on sale (LDLC); Unknown if Sony still sells it |
| NW-ZX505 / ZX507 | 9 (retailers; one search claim of 11 is unconfirmed) | 16 GB / 64 GB (**Sony**) | Nov 2019 | ZX507 about EUR 830 / US$830 (**Sony** press, review) | Reported discontinued about 3-4 years after launch (a review) |
| NW-A306 / A307 | 12 | A306 32 GB, A307 64 GB (press) | early 2023 | A306 US$349.99 | Current as far as seen; Unknown |
| NW-ZX707 | 12 | 64 GB (about 47 GB free, **Sony**) | Feb 2023 | US$899.99 / JPY 104,500 | Current as far as seen; Unknown |
| NW-WM1AM2 / WM1ZM2 | 11 (ZM2 spec page) | 128 GB / 256 GB (about 215 GB free) | Feb-Jun 2022 | US$1,399.99 / US$3,699.99 | Current as far as seen; Unknown |

- Card: ZX707 up to 1 TB (a retailer). A105: Best Buy says 2 TB, a store says 128 GB: conflicting. Others **Unknown**.
- Chip: **Unknown** (no source found).
- Popularity: the A300 series has a very long Head-Fi thread (page 210+ seen). WM1AM2/ZM2 and ZX507 also have long Head-Fi threads. Sony is the best-known maker, so the group is widely owned. No sales numbers.
- Track limit: **Sony** (ZX500 guide) says it is "confirmed" for up to 20,000 tracks across memory and card. Not a hard limit.
- In-production status per model needs a Sony page check: **Unknown**.

## 2. Connecting to a Mac

- **MTP, not mass storage (A306/ZX500/WM1M2, **Sony** guides).** The Mac steps tell users to install Google's **Android File Transfer**, connect, pick **[File Transfer]** on the player's "Use USB for" menu, and drag into the **[Music]** folder in Finder. Sony says it does not guarantee all functions and that this may stop working. The A306 support page says the app is no longer downloadable (since July 2024) and that Sony's Content Transfer for Mac does not support these models (search summary). So no drive appears on a Mac. This is why a card reader is needed.
- A105: a Sony community post says no manual mentions MTP, and a Linux owner could not enable it. The A105 guide's Mac page was not read: **Unknown**, but expect the same MTP mode.
- The older mass-storage Walkmans (A45 etc.) are different; see `SONY_WALKMAN.md`.
- **USB IDs:** vendor `054c` (Sony). No product ID found for any of these models: **Unknown**. Not found in libmtp logs either (only old NWZ models). Mac manufacturer/product/serial strings: **Unknown**. Not needed for the card-reader path anyway; the card has no USB IDs.
- **Card file system:** the guides do not state it. Sony says use a card **formatted on the player** and gives no guarantee for other cards (Sony). Format path: Settings > Storage > card > Storage settings > Format. exFAT vs FAT32 on an on-device format: **Unknown**.
- Card volume name: the guides say the card's root is "a folder named after the card" in the player's file view. The card's own label: **Unknown**.
- Adopted storage: the player might offer it (stock Android option); Sony says nothing. See base note: tell owners to keep it portable. **Unknown** whether Sony hides the option.
- macOS quirks with a card in a reader: none specific found. Sony says to unmount on the player before pulling the card, or the player may misbehave (**Sony**).

## 3. Folder layout

- **Sony:** "Music player" imports the **Music** folder on internal memory, the **Download** folder on internal memory, and the **Music** folder on the card. Do not rename Music or Download.
- Music files directly in the card root are **not** seen.
- Depth: files up to the 8th level are read. The guide also says folders at the 8th level are not recognised (self-contradictory). Stay shallow: Music/Artist/Album/track is fine.
- Extra folders: the user can register up to 10 more folders (internal or card) under the app's "Folders to be imported" setting (**Sony**). QueueSync cannot set that from a card, so use `Music/`.
- Video can be copied into `Music/`, but the Music player plays audio only (**Sony**).
- Podcasts/Audiobooks: the guides do not list `Podcasts/` or `Audiobooks/`. Android's own scan flags them (base note), but Sony's app reads only Music, Download and the extra folders: **Unknown** whether `Podcasts/` or `Audiobooks/` on the card ever appears in the app.
- Never touch: `Android/`, `LOST.DIR/`, any `.nomedia`. The playlist storage is internal (see 5).

## 4. Music

- **Sony (ZX500 guide):** MP3 (32-320 kbps, 32-48 kHz), WMA, FLAC 16/24-bit 8-384 kHz, WAV 16/24/32-bit to 384 kHz, AAC and HE-AAC (.m4a/.mp4/.3gp), **Apple Lossless (.m4a) 16/24-bit to 384 kHz**, **AIFF** 16/24/32-bit to 384 kHz, DSD (.dsf/.dff, 2.8 to 11.2 MHz), APE (to 2 GB), MQA. No Ogg/Opus listed (Android itself may play them: **Unknown**). Files of 4 GB or more do not play. DRM files do not play.
- Fits Apple Music exports: AAC and ALAC .m4a, AIFF and WAV all play.
- Same list expected for A105/ZX505 (older software): not read for those, **Unknown**.
- Tags, sort tags, compilation flag, gapless, filename length, unshowable characters: **Unknown**.
- Scan: the app builds its database on card insert; **a card with a lot of data can take about 10 minutes or more** (**Sony**). Removing the card clears the play queue, position, and the favourites/bookmarks for tracks on that card (**Sony**).
- Browse: library screen by Playlists, Artist, Album etc. plus a Folders view: **Unknown** in detail.
- Sony's own "Music Center for PC" (Windows only) is the tool Sony recommends. Mac has none for these models.

## 5. Playlists

- **Sony:** the app recognises **m3u** as a playlist. m3u8 is not mentioned in the Walkman guides (Music Center for PC edits .m3u/.m3u8, a different product). The extension needed on the player: **Unknown**.
- Where playlists go: the guide's folder diagram shows a playlist file (.m3u) next to the Music folder but does not give the exact folder: **Unknown**. Sony's own route imports them through Music Center (Windows) to internal memory **or** the card, not both at once.
- Path style, encoding, BOM, line endings, #EXTINF, limits: **Unknown**. Sony says playlists from other makers' products may not import (Music Center page).
- A transferred playlist cannot be edited on the player (marked "2"; created ones are "1"). To edit, copy into a new playlist. Cannot add cover art to playlists.
- Own playlists live in the app's database on internal storage, not on the card: **Unknown** (inferred, no file found).
- Net: playlist import from a hand-placed .m3u on the card is **unproven**. Top checklist item.

## 6. Album art

- **Sony support pages (older Walkmans):** only **JPEG** art shows; WAV files cannot take art; art may not show for songs copied by Finder/Explorer rather than Sony's own software. Re-add art on the computer and re-copy.
- Folder images (`cover.jpg`), size limits, progressive JPEG: **Unknown**.
- A306 owners report no art on a car head unit over USB and Bluetooth (a Sony community thread; unresolved).
- So embed baseline JPEG art in the files. Whether that holds for the Android models: **Unknown**.

## 7. Audiobooks, podcasts

- No audiobook or podcast mode in the guides. Resume position/speed for .m4b: **Unknown**. Podcast apps (Google Play) can be installed: not tested.

## 8. Video and photos

- Video: the Music player ignores it. The Android gallery and video apps exist (stock Android); codec limits: **Unknown**. Photos: **Unknown**.

## 9. Other

- Lyrics (**Sony**): `.lrc` beside the song with the **same file name**, **UTF-8**, up to 512 KB, CR/CRLF/LF accepted. Embedded lyrics: **Unknown**.
- Play counts/ratings on a file the Mac can read: **Unknown** (none found; favourites live in the app and vanish when the card is removed).
- Wi-Fi, Bluetooth (LDAC), streaming, USB-DAC mode (054c:0b8c is the old A45 DAC; the A300 DAC IDs: **Unknown**).

## 10. Firmware

- A300/ZX707: updates listed on Sony's support pages; version and dates **Unknown** (page not read). Check in Settings > About. Update on the player over Wi-Fi or via Sony's updater. Custom firmware: none known for these (**Unknown**).

## 11. What this means for QueueSync

- **No USB path at all** for these models: card reader only. Say clearly: "a Mac cannot see the Walkman as a drive".
- Definition: a Sony-Android player on top of the Android base. Music into `Music/`; leave `Podcasts/` and `Audiobooks/` off until checked (the Sony app may not import them).
- Formats: M4A (AAC), ALAC, AIFF, WAV, FLAC, MP3 all fine; nothing needs converting. Tell users 4 GB file limit.
- Art: embedded JPEG, baseline. Folder art unproven.
- Playlists: write relative UTF-8 `.m3u` but expect to need on-device testing; mark playlist support "unverified".
- Lyrics: `.lrc` UTF-8, same name, same folder.
- First scan can take 10 minutes or more; tell users to wait.
- Recognition: no USB IDs. The card shows `Music/` plus `Android/`; Sony cards may be formatted on the player (**Sony** advice). Ask the owner for the model.
- All five series can share one definition; the A100/ZX500 (Android 9) may differ in `Audiobooks/` and `Recordings/` (base note).
- Older mass-storage Sony Walkmans (A40/A50/WM1) are a separate definition (`SONY_WALKMAN.md`).

## 12. Device checklist

- [ ] Does a hand-placed `.m3u` / `.m3u8` on the card import? Which folder, relative vs absolute, BOM, EXTINF?
- [ ] Where does the player store its own playlists and the imported ones?
- [ ] Does cover.jpg in an album folder work? Max art size; progressive JPEG?
- [ ] Do `._*` and `.DS_Store` appear as tracks?
- [ ] Is `Audiobooks/` or `Podcasts/` on the card shown in the Music player?
- [ ] Card file system and partition table after an on-device format; the card's label.
- [ ] Is the "adopt as internal" option offered?
- [ ] Do the A105 and ZX505 show a mass-storage mode? (A105 Mac guide.)
- [ ] USB IDs for each model in File Transfer mode (`system_profiler SPUSBDataType`).
- [ ] Tag support: album artist, disc, compilation, sort tags; Ogg/Opus.
- [ ] Max card size per model; whether exFAT cards from a Mac are accepted.
- [ ] Current in-production status per model; latest firmware.

## 13. Sources

https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002433025.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002432989.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002433004.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002433012.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002433017.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002432946.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002432970.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002433006.html
https://helpguide.sony.net/dmp/nwzx500/v1/en/contents/TP0002432945.html
https://helpguide.sony.net/dmp/nwwm1m2/v1/en/contents/TP1000464578.html
https://helpguide.sony.net/dmp/130405/v1/en/contents/TP1002318292.html
https://www.sony.co.in/electronics/support/digital-music-players-nw-nwz-a-series/nw-a306/articles/00044842
https://www.sony.co.in/walkman/products/nw-a306/spec
https://www.sony-asia.com/walkman/products/nw-zx707/spec
https://sony.mediaroom.com/2023-01-26-Sony-Electronics-Unveils-Two-New-Walkman-R-with-Enhanced-Sound-Quality-and-Longer-Battery-Life-Including-the-NW-ZX707-Premium-Walkman
https://www.sony.com.au/electronics/walkman/nw-wm1zm2/specifications
https://www.mynewsdesk.com/sony-europe/pressreleases/multi-source-music-with-high-quality-sound-introducing-sonys-new-walkman-r-nw-zx507-2914770
https://helpguide.sony.net/dmp/nwa100/v1/en/contents/TP0002432979.html
https://community.sony.de/t5/portable-audio/enable-mtp-mode-on-nw-a105/td-p/3817802
https://www.sony.co.nz/electronics/support/digital-music-players-nw-nwz-e-series/articles/00152808
https://www.head-fi.org/threads/new-sony-walkman-nw-a300-series-android-12.966467/page-210
https://www.sony.co.in/electronics/support/articles/MC4PC010030/

## Re-check, 2026-12-10 (before writing the definition)

Sony's Help Guides read again (A100, A306, ZX500, ZX700, WM1AM2, WM1AM3; not
every page for every model). These settle or correct the sections above:

- **Wrong model:** guide 130405 is the **NW-WM1AM3/ZM3**'s, not the
  WM1AM2's. Those newer models belong in the same definition; only their
  folder page was read. The A306's guide is 1301, the ZX700's 1302.
- **Folders (A306, ZX700, WM1AM3):** Music player imports only `Music` on
  the card, eight levels deep, plus up to 10 folders the owner adds.
- **Playlists:** "can recognize the m3u file format" (A100, A306, ZX500,
  WM1AM2). The folder diagram (seen on the WM1AM3's page) shows the `.m3u`
  directly inside `Music`, on the internal memory; the card's diagram shows
  none. Path style and encoding aren't stated. QueueSync can't write
  playlists inside the music folder, so they're off.
- **Formats (A100, A306, ZX500, ZX700, WM1AM2):** MP3, AAC, Apple Lossless
  (24-bit, 384 kHz), AIFF, FLAC, WAV; files of 4 GB or more don't play.
- **Card (A306, ZX500):** Sony says to format it on the player first;
  removing it erases the playback position and play queue; a full one can
  take 10 minutes or longer to read.
- **Database (A100, A306):** Music player's Settings has Update database
  and Rebuild database.
- **Not found:** card file systems, covers on these models, `.m4b`, models
  still sold (Sony's product pages refused to load).

## Help Guides read in full, 2026-12-11

Closes the gap above: every page of the six guides (A100, A300, ZX500, ZX700,
WM1AM2, WM1AM3) downloaded and searched; the card, folder, playlist, cover,
format and settings pages read.

- **Removing the card (new):** besides the place and play queue, it loses the
  favorites stored for the card; on the A300, ZX700, WM1AM2 and WM1AM3, also
  "Playlist registration information for tracks stored on the microSD card".
- **Unmount first (new):** Settings › Storage, then the eject icon (A100,
  ZX500, WM1AM2) or options › Eject (A300, ZX700, WM1AM3).
- **Formatting:** the WM1AM3 calls it "Format SD card for portable storage".
- **Covers:** JPEG (baseline and progressive) and PNG show. An image named
  like its album's folder also works; `cover.jpg` isn't mentioned.
- **Playlists:** can go on the card, but only by Music Center for PC; path
  style still isn't stated, so they stay off.
- **Formats, folders, 4 GB limit:** the same in all six, as above.
- **Not in any guide:** card file systems, `.m4b`.

## Owner reports on hand-made playlists, 2026-12-12

For "Playlists inside the music folder (Sony Android Walkmans)" (#180).
English and Japanese owner reports, blogs and Sony Japan's A300 guide. No
proof (photos, logs) in any of them. Labels: **Owner** (their own test),
**Developer** (a tool's author says they tested), **Sony**, **Snippet**
(search summary only, page not read).

- **Inside `Music`, not elsewhere:** every report puts the playlist in
  `Music` or a subfolder of it.
  - **Developer** (M3U Playlist Builder, a Mac app): tested on an NW-A300
    and NW-A50, **on the card**: `.m3u8` directly in `Music`, songs
    relative to it (`Artist1/Album1/Title1.m4a` in its example tree).
  - **Owner** (michisugara.jp, NW-A106, 2019): `.m3u8` in
    `Music/プレイリスト/` with relative paths showed after Update database.
    **Internal memory only**; the author had no card. `#EXTINF` optional
    (their reading).
  - **Owner** (Yahoo Chiebukuro, NW-A300, Dec 2025): MusicBee `.m3u8`.
    `/WALKMAN/Music/Artist/Album/song.mp3` and `/Music/Artist/...` showed no
    songs; `../Artist/Album/song.mp3` worked, so the file was likely in a
    subfolder of `Music`. Storage and folder not stated.
  - walkman-sync-linux-android (GitHub) writes relative `.m3u8` into
    `Music/` for the A100, ZX500, A300, ZX700 and WM1AM2; no test stated.
- **Paths:** relative ones work; ones starting with `/` failed (one
  owner). The lonely1.jp A306 blog rewrites a Mac's absolute paths as
  relative ones for the same reason. **Snippet:** another blog says `../`
  from a subfolder was not read; it conflicts with the A300 owner above.
- **Card caution:** a Chiebukuro answer (NW-A55 owner, NW-A306 asker, 2023)
  says songs on the card drop out of playlists; matches **Sony**'s warning
  that removing the card loses playlist registration for its songs.
- **Sony Japan's A300 guide:** the folder diagram shows "プレイリストファイル
  （.m3u）" under internal memory only, none on the card. The extra-folder
  page ("取り込みフォルダー") speaks only of music, not playlists. The only
  route described is Music Center for PC.
- **Not read:** Head-Fi (bot check); no Reddit threads on these models
  found; Facebook groups not searchable.
- **Net:** a relative `.m3u8` (or `.m3u`) in `Music`, or in a subfolder
  with `../` paths, is what owners use. On the card it rests on one
  developer's claim; an owner's report with proof is still needed.

Sources:
https://apps.takaaki024.com/m3u-playlist-builder/
https://michisugara.jp/walkman_playlist_a100/
https://detail.chiebukuro.yahoo.co.jp/qa/question_detail/q11322958101
https://detail.chiebukuro.yahoo.co.jp/qa/question_detail/q11281400541
https://lonely1.jp/2025/04/21/mac-walkman-playlist/
https://github.com/cardner/walkman-sync-linux-android
https://www.sony.jp/support/walkman/guide/nw-a300s/contents/TP1000735377.html
https://www.sony.jp/support/walkman/guide/nw-a300s/contents/TP1000726022.html
https://www.sony.jp/support/walkman/guide/nw-a300s/contents/TP1000735376.html
https://www.sony.jp/support/walkman/guide/nw-a300s/contents/TP1000725953.html

**Built, 2026-12-12 (#180):** playlists on, on the app developer's word:
`.m3u8`, UTF-8 with a BOM (as Music Center's own files, per the A100
blog), `#EXTINF`, directly in `Music`, songs relative to it
(`Artist/Album/01 Song.m4a`). The definition's `appNote` says on the Music
tab that this is untested. An owner's report with proof would settle it.
