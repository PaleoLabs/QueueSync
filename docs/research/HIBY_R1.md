# HiBy R1: research for its player definition

For "HiBy R1 profile" (#9). Researched 2026-12-01. Each answer is labelled:

- **HiBy** — HiBy's own guide, FAQ, spec page or firmware notes.
- **Sonix** — Sonix Player's README, FEATURES.md and source code
  (Tartarus6/sonix-player, read 2026-12-01).
- **Users** — reviews and forum posts.
- **Unknown** — nothing found; goes on the device checklist below.

Where sources disagree, both are given.

The R1's definition is `PlayerDefinitions/players/hiby.r1.json`, on the
X1600E family base it shares with the R3 II (2025) and R3 Pro II (#168;
see HIBY_R2_R3_II.md › "The X1600E family base"). Its Sonix firmware,
firmware sources and R1-only facts stay in its own file.

## The player in one paragraph

A small touchscreen player running HiBy OS (Linux 4.4) on an **Ingenic
X1600E** chip, the same chip maker as the Shanling Q2. No internal
storage: everything is on one microSD card (up to 2 TB). It updates itself
over Wi‑Fi, or from an `.upt` file on the card. Released October 2024.

## Maker's documents (read 2026-12-07)

Read again, as text: HiBy's R1 user manual, spec page and firmware page,
the X1600 FAQ (R1, R3 Pro II, R3 II 2025) and the mass storage guide, in
English, and the manual, FAQ and firmware page in Chinese
(`guide.hiby.com/docs/…`, the same paths without `/en`).

- **USB:** *System → USB working mode*: Automatic, **Device** (the player
  is a drive) or OTG. Matches the connect steps. Firmware 1.2 "fixed the
  issue where MacOS cannot read&write R1 storage via USB".
- **Formats (spec):** WAV, FLAC, AIFF, Apple Lossless, DSD, APE, WMA
  Lossless; MP3, OGG, WMA, AAC. The FAQ lists `m4a` and `aac`. All five
  of Apple's formats, and FLAC.
- **Library:** *Update database* scans by hand; *Music update mode*
  Automatic rescans when a card goes in or out or USB is plugged in or
  out (the Chinese manual says both ways; the English says "plugged
  in"). Matches the library-scan step. FAQ: at most 5,800 files (6,200
  with CUE).
- **Covers:** the two orders disagree. Manual: same-name picture >
  `folder` > `cover` > `front` > embedded. FAQ: **embedded first**, then
  same-name, `front`, `cover`, `folder`. So on HiBy's word a song with art
  inside may show that instead of `cover.jpg`. Either way `cover.jpg` is
  read for songs without art, which the design needs. Sizes: manual "in
  principle" 1024 × 1024; FAQ JPG unlimited, PNG 1024, BMP 2048.
- **Playlists (FAQ):** "Import and export playlist": the imported and
  exported `.m3u` files are in `playlist_data` on the card. `.m3u`/`.m3u8`;
  UTF-8 with BOM recommended; relative paths recommended, measured from the
  playlist's folder; absolute paths need `a:\` (card) and then work from
  any folder. HiBy's relative example keeps the playlist **beside** the
  songs; it never shows `..`, which QueueSync's playlists in
  `playlist_data` need. Nothing says whether stock reads the folder by
  itself or needs an import (see Playlists below).
- **Firmware:** the English page lists 1.0–1.3 with no files. The
  **Chinese page lists 1.2, 1.3, 1.4 and 1.6 with download links** on
  Baidu Netdisk (with extraction codes): 1.4 added `.m4b` and a region
  and time zone choice; 1.6 added a play-key setting and lyric colours and
  "fixed incomplete song scans". No 2.0 on any HiBy page. The Baidu files
  weren't fetched (Baidu needs its own account or app), so the community
  copy's checksum isn't compared with HiBy's.
- **Recovery:** the manual names two ways: in the button table, hold
  **Volume Up** while starting to force upgrade mode; in the firmware
  section, with the player off, press **play/pause and power** together.
  The FAQ: "the key varies by model". QueueSync gives play/pause and power.
- **Version:** *About* is its own entry on the home screen (Music,
  Streaming, Wireless, E-book, System, About), not inside System.
- **Not in any HiBy document:** where stock keeps its library, other
  folders it makes, forward slashes or `..` in playlists, line endings.

## Answers

### Connecting to a Mac
- **HiBy:** set *System → USB working mode* to **Device** (or Automatic);
  it then shows up as an ordinary drive (USB mass storage).
- **HiBy:** firmware 1.2 "fixed the issue where MacOS cannot read & write R1
  storage via USB". Anything older than 1.2 can't be synced over USB.
- **HiBy:** reads FAT32, exFAT and NTFS, on MBR or GPT. **exFAT is
  recommended** for Macs (a Mac can't write NTFS).
- **Users:** a card reader is faster than the USB cable.
- **Sonix (source, `usb.c`): how it identifies itself over USB.** Sonix
  copies what the stock firmware reports, so both should look the same:
  USB vendor `0x32BB` (HiBy), product `0x0101`, manufacturer "HiBy",
  product "R1", disk "HiBy" / "R1 U-DISK". That is **not** the Q2's
  identity (the Q2 shows Linux's generic gadget, "ingenic"), and the
  product string tells the R1 from the R3 Pro II. Firmware can't be told
  apart this way.
- **✅ Device (Sonix 1.3.3, 2026‑12‑01):** vendor `0x32BB`, product
  `0x0101`, version `0x0100`, manufacturer "HiBy", product "R1", serial
  number "HiBy R1", disk "R1 U-DISK", USB 2.0 (480 Mb/s).
- **✅ Device (HiBy stock firmware, 2026‑12‑05):** the same vendor and
  product IDs and disk "HiBy" / "R1 U-DISK" (revision `000`), but **no USB
  strings at all**: no manufacturer, product or serial number. So the
  signature is the IDs plus either the product "R1" or that disk (#91).
- **✅ Device:** the card is exFAT with **no partition table** (the file
  system starts at sector 0; `diskutil` shows the whole disk as the
  volume). Volume name on the maintainer's card: "Hiby-R1".

### Music
- **HiBy (spec):** plays MP3, AAC, WAV, AIFF and Apple Lossless (ALAC), so
  all five formats Apple's apps give. Also FLAC, DSD, OGG, WMA, APE.
- **HiBy:** library scan is *Automatic* by default (rescans when a card
  is inserted or USB is unplugged) or *Manual*. Manual:
  *Music → gear icon → Update database*.
- **HiBy (FAQ, for this chip):** the library holds at most **5,800 files**
  (6,200 with CUE sheets). **Users (one review):** "50,000 track limit".
  These disagree; see "Open questions" below.
- **Users:** a scan can stall or skip songs when a file has odd tags or
  unreadable embedded artwork. Large libraries take about 20+ minutes to
  scan. The library belongs to the card: swapping cards needs a rescan.
- **Unknown:** whether every `.m4a` from Apple Music (AAC and ALAC) really
  plays; name-length limits; characters it can't show.

### Playlists
- **HiBy:** `.m3u` and `.m3u8` files in a folder called **`playlist_data`**
  at the card root.
- **HiBy:** paths can be **relative to the playlist file's folder**
  (recommended; HiBy's example has the playlist beside the songs, so
  `..\Music\Artist\Album\01 Song.flac` is QueueSync's case, not HiBy's
  example), or **absolute with a drive letter**: `a:\Music\…` (`a:` = the
  card), which works from any folder.
- **HiBy:** text encoding UTF-8 **with byte-order mark is recommended**;
  UTF-8 without one, and UTF-16, also work.
- **HiBy:** no limit on playlists or on songs per playlist.
- **Users:** playlists show up after the library is updated. If not:
  *Music → star/heart icon → Playlists → Load playlist*.
- **HiBy (FAQ):** calls it "Import and export playlist", which suggests
  stock imports by hand, against the users above.
- **✅ Device (HiBy 1.6, 2026‑12‑16, #24): stock imports by hand.** After
  a copy over USB and an unplug, a new playlist file didn't show and a
  changed one kept its old three songs. *Music → the folder with a star,
  at the top right beside the gear → Playlists → Load playlist* brought in
  the new one, and *Overwrite* updated the changed one to two songs, with
  no restart. For a name it already has, the R1 asks *Skip*, *Overwrite* or
  *Keep both*, with a *Do not ask again* box (not tried).
- **✅ Device (HiBy 1.6):** all five test playlists play with every song:
  backslashes + BOM + CRLF, forward slashes + LF, `a:\`, no `#EXTINF`,
  `.m3u8`.
- **✅ Device (HiBy 1.6): loaded playlists are kept on the player, not the
  card.** With a spare card that held only the test kit, the R1 still
  listed the playlists from the other card. So the test playlists being
  listed before *Load playlist* on that card doesn't show automatic
  loading: they had probably been loaded from the first card.
- **Unknown:** whether *Update database* brings in playlists too (not
  tried on its own with a new file).

**What this means for QueueSync:** the relative style with forward
slashes, which QueueSync writes, works on both firmwares.

### Album covers
- **HiBy:** reads embedded art and image files beside the songs:
  `.jpg`, `.jpeg`, `.png`, `.bmp`.
- **HiBy:** the guide and the FAQ give file name orders that disagree.
  Both read names starting with `cover`, `folder` and `front`, and an image
  named like the song file, so QueueSync's `cover.jpg` is read either way.
  The guide puts embedded art last, the FAQ first.
- **HiBy:** size limits disagree. The manual says "no more than 1024×1024";
  the FAQ says JPG "unlimited", PNG 1024, BMP 2048.
- **Users (one review):** keep art at 500×500 or less and under 150 KB, or
  scrolling the library slows down. Covers reload on every track change.
- **Suggestion:** write `cover.jpg` at **500 px** (Q2: 1000 px). Small and
  safe under every figure above.

### Audiobooks and podcasts
- **HiBy:** no audiobook or podcast mode. Firmware 1.4 added playback of
  `.m4b` files, but they play as ordinary songs. "Power-off memory" only
  resumes the last song after a restart; there's no place kept per book.
- So both stay **off** (like Q2 stock).
- **Users:** a community "HiBy R1 Audiobook Mod" (a modified firmware based
  on 1.6, on GitHub, two forks) adds an audiobook app with a remembered
  place per book and bookmarks. Unofficial; playback stops when you leave
  the app. For syncing: stock plus audiobooks in `Audiobooks` (MP3, M4B),
  no podcasts. Not built in (2026-12-09, #23): one person, last release
  in September 2026, about 220 downloads per release; its users choose
  "Other or modified firmware…" from stock.
- **Users:** GabagoolOS (SmallGaps/gabagoolOS, from 2026-11) is a Rockbox
  build that runs from `.rockbox` on the card, with a boot menu beside
  HiBy's firmware; it syncs like Rockbox ("Based on: Rockbox", #48) and
  its podcasts are online only. No definition (#51).

### Photos
- **HiBy:** no photo viewer. Pictures are used only for album covers and
  screensavers (a `screensavers` folder, at most 16 pictures). The e-book
  reader opens `.txt` only. Photos stay **off**.

### Lyrics
- **Sonix (source, `lyrics.c`, `metadata.c`, `lrclib.c`, read 2026-12-12;
  FEATURES.md):** looks for a `.lrc` beside the song, named like the song
  file or like its title; then lyrics inside the file: MP3 `USLT` and
  synced `SYLT`, M4A `©lyr`, FLAC/Ogg `LYRICS` (and `UNSYNCEDLYRICS`,
  `SYNCEDLYRICS`), synced winning over plain; then a `.txt` beside the
  song. Synced lyrics follow the song line by line.
- **Sonix:** with no lyrics, it offers to search LRCLIB over Wi‑Fi (turning
  Wi‑Fi on if needed); you pick from the matches (synced or plain). The
  choice is saved as `<song file name>.lrc` beside the song on the card.
- **✅ Device (Sonix, 2026‑12‑12):** LRCLIB search listed several synced
  matches for one song; the chosen one scrolled in time.
  `Music/AC_DC/Back In Black/09 Shake A Leg.lrc` appeared beside
  `09 Shake A Leg.mp3`.
- So Sonix needs no lyrics files from QueueSync ("Lyrics on the card",
  #115). The player's own `.lrc` files must survive syncs and leave with
  their song (#198).
- **Unknown (stock):** lyrics colours arrived in 1.6 (see Firmware); `.lrc`
  versus embedded not checked.

### Firmware
- **HiBy:** 1.0 (2024‑10), 1.1, 1.2 (2024‑12, Mac USB fix), 1.3 (2025‑01),
  1.4 (`.m4b`), 1.6 (song-scan fix); 1.4 and 1.6 only on the Chinese
  firmware page. An earlier version of this note listed a "2.0" (parametric
  EQ, games, scheduled pause, playlist changes); no HiBy page has it, and
  those sound like Sonix's features. Dropped (2026-12-07).
- **HiBy:** updates over Wi‑Fi (*System → Firmware update → Network
  upgrade*; a card must be in) or from an `.upt` file in the card's root
  (*TF card upgrade*). QueueSync installs stock 1.6 and Sonix from the
  card (#68; see "Installing firmware" below), with no update notices.
- **HiBy:** version under *About* on the home screen (tapping it
  repeatedly opens Developer Options, which then appear under System).

### Items on the card QueueSync must not touch
- **HiBy:** `screensavers/`, `radio.txt`, firmware `.upt` files in the root.
- `playlist_data/` is shared: QueueSync writes its playlists there, and the
  player also saves the playlists you make on it there. QueueSync must
  only replace the playlists it wrote itself.
- **✅ Sonix (device):** keeps its databases in `.local/` (`library.db`,
  `audiobooks.db`, `podcast.db`, `radio.db`, `thumbnails`,
  `waveform.dat`, with `-journal` files). On a fresh card that's all it
  makes.
- **Unknown (stock):** where the library database lives, and any other
  folders the player makes.

## Custom firmware: Sonix and its forks

- **Users:** Sonix is a community firmware that replaces the R1's whole
  system. It's installed like an HiBy update (`r1.upt` on the card root),
  and you go back by flashing HiBy's own file. GPL‑3.0. Lineage: M4ttia's
  Sonix → Tartarus6's "Sonix Player" → forks such as Bidhata's mod,
  Rage‑os, SonixOS HUE and Sonix Books, each with its own extras.
- **The maintainer's R1:** runs Tartarus6's **Sonix Player 1.3.3**, the main line
  the other forks start from
  (https://github.com/Tartarus6/sonix-player/releases/tag/v1.3.3). One
  build runs on both the R1 and the R3 Pro II.
- **Sonix:** what changes for syncing (README, FEATURES.md, source).
  Bidhata's fork says the same about folders.
  - **USB storage:** with the player on, the card shows up as a drive.
    With *Detect changes* on, the library picks up new music when you
    unplug. (Same USB identity as stock; see "Connecting to a Mac".)
  - **✅ Device: sometimes the Mac doesn't see it at all** (nothing on the
    USB bus, any cable or port) until the player is **restarted**. Same as
    Sonix issue #123 (1.3.3, Mac). The code gives up on USB storage for
    good if the card isn't ready when the player starts, and USB DAC mode
    or ADB also turn it off.
  - **✅ Device: after the Mac writes to the card, the player can keep
    reading the old copy until it restarts.** New files showed up after a
    rescan, but a playlist the Mac had changed still imported with its
    old three songs ("found 3, missing 0") until the player was restarted;
    then it imported with two. The card itself was fine (`diskutil
    verifyVolume` OK, the file had two songs). **So:** after a sync,
    restart the player before rescanning and importing. Reported as
    [Sonix #129](https://github.com/Tartarus6/sonix-player/issues/129).
  - **✅ Device (2026‑12‑01): "Detect changes" works, but in the
    background, and slowly.** It's under *Music → gear icon → Scan
    options*, with *Scan music library* (the manual scan) and *Detect
    changed tracks* (also re-reads files whose date changed, "so it takes
    longer"). Its own description: at startup, and when the card comes
    back from a computer, new tracks in the scanned folders are added and
    deleted ones taken out, in the background, "with an icon in the status
    bar". Tests, with about 9,800 songs on the card and both switches on:
    - Card reader, about 9,800 songs added, R1 restarted: nothing new
      showed straight away; a manual scan brought it in (probably before
      the background check had finished).
    - Over USB, one artist removed, R1 restarted: the artist was still
      listed, its songs wouldn't play (no cover, no sound); a couple of
      minutes later it was gone with no scan.
    - Over USB, the same artist added back, R1 restarted: it came back
      after about a minute, with no scan. While it checked, an icon
      showed beside the volume in the status bar.
    **So:** after a sync, restart the R1 and allow a few minutes (watch
    for the status-bar icon); if the changes don't show, *Scan music
    library*. The after-sync step says this.
  - **Library:** you choose which folders of the card are scanned. ✅
    Device: there's no *Settings → Music*; the first scan from the Music
    screen asks, listing the card's top-level folders except `Audiobooks`
    and `Podcast` (the maintainer's card: `Music` ticked by default,
    `playlist_data` not). Plays every format Apple's apps give (`.m4a`,
    `.m4b`, `.mp3`, `.wav`, `.aif`/`.aiff`, and more).
  - **Playlists are kept in the player's own database, not as files.**
    `.m3u` and `.m3u8` files come in only through *Import*, by hand, from
    a `Playlist` folder or from stock's `playlist_data` folder; both are
    offered. Importing a name that already exists can replace it. Paths
    may be relative to the playlist's folder, start with `a:\`, or be
    absolute; backslashes and forward slashes both work; a UTF-8 BOM is
    skipped; `#EXTINF` lines are read. At most 5,000 songs per imported
    playlist. Playlists it backs up to the card go in `Playlist`, marked
    as its own.
    ✅ Device: *Import* is the **icon-only button at the top right of
    Music → Playlists** (easy to miss). It lists `.m3u`/`.m3u8` files in
    the card root, `Playlist` and `playlist_data` (not subfolders), each
    with its folder underneath. All five test playlists imported with
    every song: backslashes + BOM + CRLF, forward slashes + LF, `a:\`,
    no `#EXTINF`, `.m3u8`. A playlist whose name already exists is listed
    with a ⚠ and **starts unticked**; tick it and *Import* asks
    "Overwrite playlists?", and *Overwrite* replaces it. Afterwards it
    shows "found N, missing N" per playlist. Scanning the library doesn't
    import playlists.
    **So:** QueueSync can write to `playlist_data` with relative paths for
    both firmwares, so a card works on either. On Sonix, playlists are
    *imported* (like the Q2). After a sync: restart the player, then
    *Import*, tick the playlists marked ⚠, and *Overwrite*.
  - **Covers:** embedded art first, then an image beside the songs:
    named like the song, then like the folder, then `cover`, `folder`,
    `front`, `albumart`, … (`.jpg`, `.jpeg`, `.png`, any case). Up to
    8 MB. QueueSync's `cover.jpg` is read (✅ device: album list and Now
    Playing).
  - **Audiobooks** in `Audiobooks`, any subfolder; a book is one file or
    a folder of files (with `CD 1`/`Disc 2` subfolders). Uses
    `Audiobooks/Author/Series/…` when tags don't say. Place kept per book,
    chapters, bookmarks. ✅ Device: an `.m4b` in `Audiobooks/<book>/`
    shows under Audiobooks (home screen) and keeps its place.
  - **Podcasts** in `Podcast` (singular), one folder per show; title, date
    and cover from the tags. Place kept per episode, heard / not heard.
    It also downloads episodes itself over Wi‑Fi (where those go isn't
    stated). ✅ Device: reached by **Home → Streaming → Podcasts** (no
    home-screen entry); an episode in `Podcast/<show>/` shows there and
    offers *Resume* where you left off. Download folder: not found.
  - **No photo feature:** the file manager opens pictures, but there's no
    photo library. Photos stay off.
  - Other folders it uses: `Ebook`, `Screensaver`, `Bootlogo`, `PEQ`,
    `Games`, `Playlist`, and `.opml` files in the root or `Podcast`.
  - Firmware update from the card (`r1.upt`) or over the internet
    (*Settings → System → Update firmware*). Version under *About*.
- **Unknown:** whether the other forks keep the same folders and
  playlist format (they go through "Other or modified firmware…").
- **Plan:** the R1 ships with two built-in firmwares, HiBy (stock) and
  Sonix (the fork on the maintainer's R1, so it can be checked). Other forks go
  through "Other or modified firmware…" (PLAYERS.md §8.1, #22).

### Sonix 1.3.4: changed names (#392)

Read 2026-12-27 in Sonix's documentation (README, FEATURES.md) and the
source of 1.3.4 (https://github.com/Tartarus6/sonix-player), for the
R3 Pro II (#391; see HIBY_R2_R3_II.md › "Sonix on the R3 Pro II"). One
program runs on both players, with the same menus and folders. **Not seen on
a real R1:** every device result in this note is from 1.3.3 or HiBy 1.6.

- **Library scan** (source): *Music → gear icon → Scan options → Rescan
  whole library*. It was *Scan music library* in 1.3.3.
- **New audiobooks need a scan by hand** (source): *Audiobooks → gear icon →
  Scan audiobooks*. *Detect changes* covers only music.
- **Version** (source): *Settings → System → About*. The R1's step said
  *Settings → About* before.
- **The playlist import screen lists at most 24 files** (source), imported
  ones included, so the rest can't be brought in. Also in 1.3.3.
- **`Screenshots`** (source): a Sonix folder in the card's top level.

## Installing firmware (#68): research, 2026-12-04

Files looked at: Sonix 1.3.3's `r1.upt` and `r3proii.upt`, Sonix's packer
(`sonix-packer/sonix_firmware_packer.sh`) and README, and a copy of stock
1.6 that a community repo keeps (`mbodenham/hiby-r1-sdk`, `1.6/r1.upt`).
Opened read-only; nothing was run or flashed.

### The `.upt` format
- **Checked:** an `.upt` is an **ISO 9660 disc image**, not a tar
  (`file` says "ISO 9660 … 'CDROM'"; Sonix builds it with `mkisofs -J -r`).
  Inside:
  - `ota_config.in`: `current_version=0`
  - `ota_v0/ota_update.in`: two entries, `kernel` (`xImage`) and `rootfs`
    (`rootfs.squashfs`), each with `img_size` and `img_md5`
  - `ota_v0/xImage.NNNN.<md5>` and `ota_v0/rootfs.squashfs.NNNN.<md5>`:
    the two images cut into 512 KB pieces, plus an
    `ota_md5_<name>.<md5 of the whole>` list of the pieces. The `<md5>` in
    a piece's name is **not** that piece's own MD5: see "Names and
    checksums inside the image" below
  - `ota_v0/ota_v0.ok` (one byte)
- **Checked: no version anywhere in the wrapper.** `ota_version` and
  `current_version` are both `0` in Sonix and in stock 1.6. Sonix's version
  is `build_version` (a build date) in
  `usr/resource/sonix/components/system-info.json` *inside* the squashfs,
  which is LZO‑compressed (`mksquashfs -comp lzo`); Apple's Compression
  framework has no LZO. **So** QueueSync takes the version from the GitHub
  release tag, not from the file.
- **R1 or R3 Pro II: there's no reliable marker in the wrapper.**
  - Sonix's `r1.upt` has `ota_v0/ota_compatibility.in` with
    `compatibility=hiby_r1_x1600_auto_rf_auto`; `r3proii.upt` has none.
    The packer doesn't write that file, so it comes from the stock R1 file
    Sonix was built from.
  - **But stock 1.6 has no `ota_compatibility.in` either.** So the file
    can name the R1, but its absence proves nothing.
  - The real model name (`device-name` in `system-info.json`) is inside
    the LZO squashfs, out of reach.
  - Sonix's README: the update "does not check which player it is given".
    A wrong file is the real risk, so QueueSync has to check it.
- **What QueueSync can check without reading the squashfs:** it's an ISO
  9660 image; `ota_v0/ota_update.in` lists a kernel and a rootfs; every
  piece's MD5 matches the `ota_md5_*` list, the piece names form the chain
  below, and the pieces add up to `img_size` / `img_md5`; sizes fit the partitions (packer: kernel ≤ 0x500000,
  rootfs ≤ 0x2D00000); if `ota_compatibility.in` is there, it names
  `hiby_r1`. Reading an ISO directory is small (sector 16 → root → `ota_v0`),
  no library needed.
- **Sizes:** Sonix 1.3.3 `r1.upt` 44.3 MB, stock 1.6 41.7 MB.

### Names and checksums inside the image (checked 2026-12-04)
Read sector by sector with a short script from Sonix 1.3.3's `r1.upt`
(44,300,288 bytes) and stock 1.6 (41,652,224 bytes, SHA‑256 as in the
next section). Both files are laid out the same way.
- **Names:** a plain ISO 9660 primary descriptor at sector 16, a Joliet one
  (`%/E`) at 17, the terminator at 18. Every entry in the primary tree has
  a Rock Ridge `NM` record (no `CE` continuation outside the root). The
  Rock Ridge and Joliet names match exactly; the longest is 56 characters,
  under Joliet's 64. The plain ISO names are cut short
  (`ROOTFS_S.10D;1`), so they're useless. **So** the reader takes Rock
  Ridge `NM` from the sector‑16 tree; Joliet at sector 17 would also do.
- **Piece names form a chain:**
  - piece `0000` is named with the MD5 of the **whole** image (= `img_md5`);
  - piece `N` is named with the MD5 of piece `N−1`;
  - the `ota_md5_<img>.<whole md5>` list holds the real MD5 of every piece,
    in order, one per line (its last line is the last piece's MD5, which
    appears in no name).
- **Piece sizes:** all 524,288 bytes except the last; together they equal
  `img_size` and `img_md5`.
- **So the reader checks:** each piece against the list, the name chain,
  and the joined pieces against `ota_update.in`.
- **Sizes against the partitions:**

  | | Sonix 1.3.3 | Stock 1.6 | Limit |
  |---|---|---|---|
  | Kernel (`xImage`) | 2,940,992 (6 pieces) | 3,731,520 (8) | 5,242,880 |
  | Rootfs | 40,939,520 (79 pieces) | 37,507,072 (72) | 47,185,920 |
- **Compatibility:** Sonix's `ota_compatibility.in` reads
  `compatibility=hiby_r1_x1600_auto_rf_auto`, so the check matches on the
  `hiby_r1` prefix. Stock 1.6 has no such file (as above).
- `ota_config.in` is `current_version=0` in both; `ota_v0.ok` is one byte.

### Stock firmware and going back
- **HiBy:** the R1 firmware page
  (guide.hiby.com/en/…/hiby_r1/firmware/) lists 1.0–1.3 with notes and **no
  download links**. The **Chinese** page (guide.hiby.com/docs/…/hiby_r1/firmware)
  lists up to 1.6, each with a Baidu Netdisk link (2026-12-07): HiBy does
  offer files, but not where QueueSync can download them. The community
  says stock 1.6 (build 2025‑12‑29) is the last; one repo calls the R1
  "end-of-life upstream".
- **Community copy of stock 1.6:** `mbodenham/hiby-r1-sdk`, `1.6/r1.upt`,
  41,652,224 bytes, MD5 `494e7bfbd46d623ceb56938c042f576e`, SHA‑256
  `9aada81995d8d2b2ed80d6cf292c62bc5f0f705e51e4f69c7e766ee67536ba60`. Not
  HiBy's; a re-host. Others mention HiBy's OTA server (`otaserver.hiby.com`
  → `oss.hiby.com`), unconfirmed.
- **Sonix README:** to go back, "flash the original firmware from HiBy's
  website" — which offers none.
- **Recovery:** HiBy's manual names both: with the player off, hold
  play/pause + power (firmware section), and hold Volume Up while starting
  (button table). A custom-firmware page also says Power + Volume Up.
  Neither is checked.
- **So** the Q2's "QueueSync keeps a copy of the stock firmware" (#44) has
  nothing to start from on the R1 unless the owner gives QueueSync a stock
  file.

### Release pace
- **Sonix (Tartarus6):** four releases so far: 1.3.1 (2026‑11‑19),
  1.3.2‑pre and 1.3.2 (11‑22), 1.3.3 (11‑26). Always `r1.upt` and
  `r3proii.upt`, GitHub SHA‑256 on each. The pre-release is marked as one.
  Sonix also updates *itself* over Wi‑Fi (*Settings → System → Update
  firmware → Via internet*).
- **Audiobook Mod (yetisoldier, #23):** about 30 releases 2026‑06‑10 →
  09‑11 (several a day in July), quiet since. File name changes every
  release (`r1-audiobooks-<version>.upt`), plus `SHA256SUMS.txt`. One
  pre-release.
- **QueueSync's check today** (`FirmwareUpdates.swift`) reads
  `releases/latest`, which leaves out pre-releases and drafts, and shows a
  release only if it's newer than the one you last dismissed. That
  already handles both paces. The Audiobook Mod would need a file-name
  pattern (`updateCheck.asset` is one fixed name today).

### Decisions (the maintainer, 2026-12-04)
- **A. Going back:** like the Q2: you choose a stock file and QueueSync
  keeps a copy. Recognised by a list of known stock checksums in the
  player JSON (1.6 to start). The help links the community copy of 1.6,
  saying it isn't HiBy's (the checksum is what makes it safe).
- **B. A file QueueSync can't confirm is for the R1:** refused. You can
  still copy it to the card yourself.
- **C. Sonix update notices:** none; Sonix updates itself. QueueSync still
  installs the latest release when you switch to Sonix.
- **D. Audiobook Mod (#23):** later.

### Other R1 firmware seen along the way
- **Compás OS** (compasplayer.org): a Rockbox-based R1 firmware, also
  shipped as `r1.upt`. Not looked at further.

## Decisions (the maintainer, 2026-12-01)

1. **The 5,800-file limit (stock):** check on the device first; add a
   "maximum songs" warning only if it's real. Sonix keeps its own index,
   so the limit may not apply there.
2. **The audiobook mod as a second firmware:** not in #9; its own issue.
3. **Where this note lives:** `docs/research/<PLAYER>.md`, in the repo.
4. **The user guide split** (PLAYERS.md §11) is part of #9.

## Device checklist (one sitting at the Mac)

Before: a few albums on the card, including one Apple Lossless and one
AAC `.m4a`, an `.m4b` book and a short podcast episode. I prepare a
`QueueSync R1 test` folder with the test playlists, a 500 px `cover.jpg`
and a song with accents and a long name; you copy it to the card.

**Done on Sonix 1.3.3, 2026‑12‑01** (results in the sections above and the
list below), **and on HiBy 1.6, 2026‑12‑16** (#24; next section).
`Scripts/make-r1-check-kit.sh` rebuilds the test kit
in `build/R1-device-check/` (`card/` mirrors the card root; `later/` holds
the changed playlist for the re-import test). Use a spare card with
nothing else on it: the test songs are easy to find, and the file limit
can't get in the way.

### Results on HiBy 1.6 (2026-12-16, #24)

- *About* says 1.6, build 2025‑12‑29.
- The Mac saw the R1 without a restart. USB IDs as on 2026‑12‑05, again
  with no USB strings.
- The ALAC and AAC songs play, the accented long name shows, and the
  500 px `cover.jpg` shows.
- Playlists: every style works, but only *Load playlist* brings in new and
  changed ones (see "Playlists" above).
- The `.m4b` in `Audiobooks` and the episode in `Podcast` are listed among
  the songs.
- Library: nothing on the screen showed an update after unplugging, so
  whether it updates by itself isn't confirmed. *Update database* was
  used for the test songs.
- Not checked: the 5,800-file limit (the spare card held only the kit),
  where the library database lives, *Power-off memory playback*, and a
  sync from QueueSync itself.

### The checklist, with Sonix's results

1. [x] *About*: 1.3.3.
2. [x] Plug in (stock: *System → USB working mode* → Device first). I read
       how it identifies itself over USB, and list what's on the card
       (the player's own folders, where its library lives).
       → Needed a player restart before the Mac saw it. Identity as the
       source says; card exFAT, no partition table; databases in `.local/`.
3. [x] Playlists in `playlist_data`, each listing the same songs:
       - relative, backslashes, with BOM, CRLF
       - relative, forward slashes, no BOM, LF
       - `a:\` drive letter
       - with and without `#EXTINF` lines
       Stock: update the library; which show up with every song, on their
       own or only after *Load playlist*? Sonix: *Import*; which import
       with every song? Then I change one playlist and you re-import it:
       does it replace the old one?
       → All five import with every song. Re-import replaces only when
       the ⚠ row is ticked and *Overwrite* confirmed, **and** only after a
       player restart (before it, the old file contents were read).
4. [x] The ALAC and AAC `.m4a` songs play.
5. [x] `cover.jpg` (500 px) shows in the album list and Now Playing.
6. [x] The song with accents and a long name shows correctly. (macOS
       wrote its name decomposed (NFD) on the exFAT card although the
       source was NFC; display and playlist matching were fine.)
7. [x] Stock: an `.m4b` plays as a song (no place kept, as expected).
       Sonix: the book in `Audiobooks/<book>/` appears under Audiobooks,
       and the episode in `Podcast/<show>/` under Podcasts; both keep
       their place.
8. [x] Sonix: which folders it scans by default (does it leave
       `Audiobooks` and `Podcast` out of the music library?).
       → Asked at the first scan; `Music` ticked; `Audiobooks` and
       `Podcast` not offered.

Side notes from copying with `ditto`: macOS left `._` files on the card
(21, removed with `dot_clean` and `rm`) and the Claude tooling an empty
`.claude/` folder (removed).

Every item that passes becomes ✅ in COMPATIBILITY.md's table. The rest stays 🔶.
The 5,800-file limit can't be checked in one sitting; it stays 🔶 with a
note.

## Sources
- HiBy R1 firmware notes: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/firmware
- HiBy R1 user manual: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/guide
- HiBy R1 spec: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/spec
- HiBy FAQ for X1600 players (R1, R3 Pro II, R3 II 2025): https://guide.hiby.com/en/docs/question/audio_player/x1600_r
- HiBy mass storage guide: https://guide.hiby.com/en/docs/guides/usb/massstorage
- HiBy's Chinese pages (manual, FAQ, firmware with Baidu links): the same paths without `/en`, e.g. https://guide.hiby.com/docs/products/audio_player/hiby_r1/firmware
- HiBy firmware 1.4 and 2.0 announcements (X): https://x.com/hiby_music/status/1910973665052614844, https://x.com/hiby_music/status/2111381712965955899
- HiBy help center (1.6 notes): https://store.hiby.com/apps/help-center
- HiFi Oasis review (2025‑12): https://www.hifioasis.com/reviews/hiby-r1-review/
- TechTactician review, firmware 2.0 (2026‑11): https://techtactician.com/hiby-r1-hands-on-review/
- Head-Fi R1 thread (scan problems, pages 15 and 22): https://www.head-fi.org/threads/hiby-r1-85-cs43131-dap-released.974698/
- HiBy R1 Audiobook Mod: https://github.com/snptrs/Hiby-R1-Audiobook-Mod, https://github.com/yetisoldier/Hiby-R1-Audiobook-Mod
- Sonix Player: https://github.com/Tartarus6/sonix-player (README, FEATURES.md; source `sonix-player/src/system/library/playlists.c`, `albumart.c`, `sonix-player/src/system/device/usb.c`, `sonix-player/src/gui/library/playlistpage.c`, `gui/streaming/streaming.c`)
- Sonix issue #123, R1 not seen by a Mac over USB on 1.3.3: https://github.com/Tartarus6/sonix-player/issues/123

## Why the definition says what it does

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's.

### Sources (checked 2026-12-01)

- HiBy's R1 user manual, spec page, firmware notes, X1600 FAQ and mass
  storage guide (stock firmware).
- Sonix Player's README, FEATURES.md and source
  (https://github.com/Tartarus6/sonix-player), which is GPL-3.0 licensed.
  We use facts from it, not code.
- An R1 on Sonix Player 1.3.3: USB identity, playlists, covers, audiobooks
  and podcasts.

- An R1 on HiBy 1.6 (2026-12-16, #24): USB identity, music, playlists and
  covers.

### Recognition

- **`recognition.usbSignatures`:** HiBy's own USB identity, which Sonix
  copies, so firmware can't be told apart this way. Checked on Sonix 1.3.3:
  vendor 0x32BB (HiBy), product 0x0101, manufacturer "HiBy", product "R1",
  disk "R1 U-DISK". The R3 Pro II runs the same firmware family, so the
  product string must match too.
- **`recognition.connectSteps`** (restart if the Mac doesn't see it): seen
  on Sonix 1.3.3 (Sonix issue #123).

### Storage

- **`fileSystems`:** HiBy also lists NTFS, which macOS can't write. exFAT
  is what HiBy recommends for Macs.
- **`mountPath` `/mnt/sd_0`:** Sonix's start-up script mounts the card
  here (UNVERIFIED on stock). Not used in playlists, whose paths are
  relative.
- **`partitionTableHiddenOverUSB`:** over USB the Mac sees the file system
  from the disk's first sector, while the player mounts the card's first
  partition: the R1 shows the Mac only that partition, as the Q2 does.
- **`partitionScheme`** none: HiBy reads MBR or GPT.
- **`cardOnlyMusicScope`** Music folder: Sonix scans only the folders you
  pick (Music by default), so music elsewhere is left out of card-only
  music.

### Features both firmwares share

- **`music`:** HiBy's spec lists all five formats Apple's apps give, and
  FLAC (in `playableFormats` since 2026-12-07, so Convert can make FLAC);
  ALAC and AAC played on Sonix 1.3.3 and HiBy 1.6.
- **`albumCovers`:** both firmwares read `cover`, `folder` and `front`
  pictures beside the songs. HiBy's size limits disagree (1024 px in the
  manual, unlimited JPEG in the FAQ), and users report slow scrolling with
  big covers: 500 px is safe under all of them. Shown in Sonix's album list
  and Now Playing.

### Playlists

- **Sonix:** HiBy's documented format: `.m3u` in `playlist_data`, paths
  relative to the playlist's folder, UTF-8 with a byte-order mark
  (recommended). QueueSync writes forward slashes; HiBy's examples only
  show backslashes. Sonix 1.3.3 imported this format, and four other
  variants, with every song (2026-12-01). Sonix keeps playlists in its own
  database: the files come in only by Import. No limit on playlists is
  known on either firmware; 1,000 keeps a runaway library sane.
- **Stock:** the same format, and `loading` is `imported` since 2026-12-16
  (#24): on HiBy 1.6, new and changed playlists came in only with *Load
  playlist*, against the users who say they appear with a library update.
  It's set in the R1's own file; the base keeps `direct` for the R3 II
  (2025) and R3 Pro II until one of them is checked. Forward slashes and
  `..` paths work.

### Reserved items (both firmwares)

The two firmwares' `reservedRootNames` are the same, so a card works on both,
except `Screenshots`, which only Sonix's has, as on the R3 Pro II.

- `r1.upt`: firmware update file (stock and Sonix).
- `screensavers`, `radio.txt`: stock's screensaver pictures and radio
  station list.
- `Ebook`, `Screensaver`, `Bootlogo`, `PEQ`, `Games`, `Playlist`,
  `Audiobooks`, `Podcast`:
  Sonix folders: e-books, screensavers, boot logo, EQ presets, games, its
  own playlist backups, and the books and shows it lists (QueueSync manages
  those on Sonix only).
- `Screenshots`: a Sonix folder (source of 1.3.4, #392).
- `sonix_player`, `batlog.txt`: Sonix's start-up script runs a
  `sonix_player` found on the card, and can write a battery log there.
- Sonix's databases are in `.local/`, hidden, so never touched.
- **`reservedNameFragments`** `.opml`: Sonix's podcast subscription
  lists, in the root or `Podcast`.

### Stock firmware

Listed first: it's what the R1 ships with.

- **`instructions.libraryScan`:** HiBy: the library updates by itself after
  USB unless Manual is chosen. On HiBy 1.6 nothing on the screen showed it
  (2026-12-16), so the step says "should" and gives *Update database*.

### Sonix Player

- **`audiobooks`:** Home screen › Audiobooks: place kept per book,
  chapters, bookmarks. No size limit is known.
- **`podcasts`:** Home › Streaming › Podcasts, one folder per show, place
  kept per episode.
- **`instructions.libraryScan`:** seen on Sonix 1.3.3: until it restarts,
  the player can keep reading a changed file's old contents
  (Tartarus6/sonix-player#129). After the restart, "Detect changes" checks
  the card in the background, with an icon beside the volume in the status
  bar: removed songs left the library a couple of minutes later, re-added
  ones came back after about one. The manual scan is the fallback. Its name,
  and the scan for audiobooks, are from the source of 1.3.4, not seen on an
  R1 (#392). The words are the R3 Pro II's.
- **`instructions.versionLocation`:** from the source of 1.3.4, not seen on an
  R1 (#392).

## Audiobooks and podcasts on stock (re-check 2026-12-14, #183)

The rule changed: audiobooks or podcasts are on when the maker mentions
them, and a mention of `.m4b` support counts for audiobooks.

- **Release notes (HiBy's guide site, English and Chinese):** firmware 1.4
  "Added support for m4b audio format" (增加 m4b 音频格式支持). So
  audiobooks are on for stock, in `Audiobooks`, the same folder Sonix uses.
- **Manual (English and Chinese):** no audiobook or podcast wording; the
  only book feature is a TXT e-book reader. "Power-off memory playback"
  resumes the last song for the whole player; "Speed play" changes speed.
- **Podcasts:** no mention anywhere from HiBy, so they stay Sonix-only.
- Not checked: HiBy's store page (HTTP 429).
