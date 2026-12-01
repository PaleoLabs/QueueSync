# HiBy R1: research for its player definition

For "HiBy R1 profile" (#9). Researched 2026-12-01. Each answer is labelled:

- **HiBy** — HiBy's own guide, FAQ, spec page or firmware notes.
- **Users** — reviews and forum posts.
- **Unknown** — nothing found; goes on the device checklist below.

Where sources disagree, both are given.

## The player in one paragraph

A small touchscreen player running HiBy OS (Linux 4.4) on an **Ingenic
X1600E** chip, the same chip maker as the Shanling Q2. No internal
storage: everything is on one microSD card (up to 2 TB). It updates itself
over Wi‑Fi, or from an `.upt` file on the card. Released October 2024.

## Answers

### Connecting to a Mac
- **HiBy:** set *System → USB working mode* to **Device** (or Automatic);
  it then shows up as an ordinary drive (USB mass storage).
- **HiBy:** firmware 1.2 "fixed the issue where MacOS cannot read & write R1
  storage via USB". Anything older than 1.2 can't be synced over USB.
- **HiBy:** reads FAT32, exFAT and NTFS, on MBR or GPT. **exFAT is
  recommended** for Macs (a Mac can't write NTFS).
- **Users:** a card reader is faster than the USB cable.
- **Unknown: how it identifies itself over USB.** Since it runs on an
  Ingenic chip with Linux, it may report exactly what the Q2 reports
  ("ingenic", Linux's storage-gadget IDs). If so, QueueSync can't tell
  the two apart on its own and must ask which one it is.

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
  (recommended), e.g. `..\Music\Artist\Album\01 Song.flac`, or **absolute
  with a drive letter**: `a:\Music\…` (`a:` = the card).
- **HiBy:** text encoding UTF-8 **with byte-order mark is recommended**;
  UTF-8 without one, and UTF-16, also work.
- **HiBy:** no limit on playlists or on songs per playlist.
- **Users:** playlists show up after the library is updated. If not:
  *Music → star/heart icon → Playlists → Load playlist*.
- **HiBy (firmware 2.0):** "optimized playlist operations", not explained.
- **Unknown:** whether forward slashes work (HiBy's examples only use
  backslashes); CRLF or LF line endings; whether `#EXTM3U`/`#EXTINF`
  lines are fine; whether loading is automatic on every firmware.

**What this means for QueueSync:** both styles already exist in the
player model (`.relative` and `.windowsDrive(letter: "a")`). The relative
style writes forward slashes today, so backslashes may need a small
option if forward slashes fail on the device.

### Album covers
- **HiBy:** reads embedded art and image files beside the songs:
  `.jpg`, `.jpeg`, `.png`, `.bmp`.
- **HiBy:** the guide and the FAQ give file name orders that disagree.
  Both read names starting with `cover`, `folder` and `front`, and an image
  named like the song file, so QueueSync's `cover.jpg` is read either way.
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
  the app. Could become a second R1 firmware later, as Q2 Pod is for the Q2.

### Photos
- **HiBy:** no photo viewer. Pictures are used only for album covers and
  screensavers (a `screensavers` folder, at most 16 pictures). The e-book
  reader opens `.txt` only. Photos stay **off**.

### Firmware
- **HiBy:** 1.0 (2024‑10), 1.1, 1.2 (2024‑12, Mac USB fix), 1.3 (2025‑01),
  1.4 (2025‑04, `.m4b`), 1.6 (song-scan fix), **2.0** (2026, parametric EQ,
  games, scheduled pause, playlist changes).
- **HiBy:** updates over Wi‑Fi (*System → Firmware update → Network
  upgrade*; a card must be in) or from an `.upt` file in the card's root
  (*TF card upgrade*). QueueSync installs nothing: no firmware install, no
  update notices.
- **HiBy:** version under *System → About* (tapping it repeatedly opens
  Developer Options).

### Items on the card QueueSync must not touch
- **HiBy:** `screensavers/`, `radio.txt`, firmware `.upt` files in the root.
- `playlist_data/` is shared: QueueSync writes its playlists there, and the
  player also saves the playlists you make on it there. QueueSync must
  only replace the playlists it wrote itself.
- **Unknown:** where the library database lives, and any other folders the
  player makes.

## Custom firmware: Sonix and its forks

- **Users:** Sonix is a community firmware that replaces the R1's whole
  system. It's installed like an HiBy update (`r1.upt` on the card root),
  and you go back by flashing HiBy's own file. GPL‑3.0. Lineage: M4ttia's
  Sonix → Tartarus6's "Sonix Player" → forks such as Bidhata's mod,
  Rage‑os, SonixOS HUE and Sonix Books, each with its own extras.
- **Users (Bidhata's mod README):** what changes for syncing:
  - USB storage still works (the card shows up as a drive).
  - You choose which folders the library scans (*Settings → Music*).
  - **Audiobooks** in an `Audiobooks` folder, a place kept per book,
    bookmarks.
  - **Podcasts** in a `Podcast` folder (singular), one folder per show, a
    place kept per episode.
  - Video in `Video`, ebooks (`.epub`) in `Ebook`, screensavers in
    `Screensaver`, presets in `PEQ`, games in `Games`.
  - Playlists: `.m3u` export and import; the folder and path style aren't
    stated.
  - Covers: read from tags; whether it reads `cover.jpg` isn't stated.
- **Unknown:** whether the other forks keep the same folders and
  playlist format.
- **Brian's R1:** runs Tartarus6's **Sonix Player 1.3.3**, the main line
  the other forks start from
  (https://github.com/Tartarus6/sonix-player/releases/tag/v1.3.3).
  The folder facts above come from Bidhata's fork; they still need
  checking against Sonix Player's own docs and on the R1.
- **Plan:** the R1 ships with two built-in firmwares, HiBy (stock) and
  Sonix (the fork on Brian's R1, so it can be checked). Other forks go
  through "Other or modified firmware…" (PLAYERS.md §8.1, #22).

## Open questions for Brian

1. **The 5,800-file limit.** If it's real, a big sync could leave songs out
   of the R1's library with no warning. QueueSync's player model has no
   "maximum songs" yet. Options: add one (a warning in the preview when
   the card goes over), or wait until the device check below shows whether
   it's real. Suggest: check first.
2. **The audiobook mod as a second firmware.** Suggest: not in #9; file
   it as an issue to look at later.
3. **Where this note lives.** Each researched player will need one. Suggest
   `docs/research/<PLAYER>.md`, kept in the repo.

## Device checklist (one sitting at the Mac)

Before: put a few albums on the card, including one Apple Lossless and
one AAC `.m4a`. I'll prepare test playlists in each style.

1. [ ] On the R1, *System → About*: note the firmware version.
2. [ ] Set *System → USB working mode* to Device, plug in. I read how it
       identifies itself over USB (compare with the Q2).
3. [ ] Before syncing: I list what's already on the card (the player's own
       folders, where its library lives).
4. [ ] Playlists: copy the test playlists into `playlist_data`, update the
       library, and note which show up with every song:
       - relative, backslashes, with BOM
       - relative, forward slashes, with BOM
       - `a:\` drive letter
       - with and without `#EXTINF` lines; CRLF and LF
5. [ ] Do they appear on their own, or only after *Load playlist*?
6. [ ] The ALAC and AAC `.m4a` songs play.
7. [ ] A 500 px `cover.jpg` shows in the album list and Now Playing.
8. [ ] An `.m4b` plays; after playing a song, does it go back to the
       book's place? (expect no)
9. [ ] A song with accents and a long name shows correctly.

Every item that passes becomes ✅ in the README table. The rest stays 🔶.

## Sources
- HiBy R1 firmware notes: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/firmware
- HiBy R1 user manual: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/guide
- HiBy R1 spec: https://guide.hiby.com/en/docs/products/audio_player/hiby_r1/spec
- HiBy FAQ for X1600 players (R1, R3 Pro II, R3 II 2025): https://guide.hiby.com/en/docs/question/audio_player/x1600_r
- HiBy mass storage guide: https://guide.hiby.com/en/docs/guides/usb/massstorage
- HiBy firmware 1.4 and 2.0 announcements (X): https://x.com/hiby_music/status/1910973665052614844, https://x.com/hiby_music/status/2111381712965955899
- HiBy help center (1.6 notes): https://store.hiby.com/apps/help-center
- HiFi Oasis review (2025‑12): https://www.hifioasis.com/reviews/hiby-r1-review/
- TechTactician review, firmware 2.0 (2026‑11): https://techtactician.com/hiby-r1-hands-on-review/
- Head-Fi R1 thread (scan problems, pages 15 and 22): https://www.head-fi.org/threads/hiby-r1-85-cs43131-dap-released.974698/
- HiBy R1 Audiobook Mod: https://github.com/snptrs/Hiby-R1-Audiobook-Mod, https://github.com/yetisoldier/Hiby-R1-Audiobook-Mod
