# HumanWare Victor Reader Stream 3 (and Stream 2): research for its player definition

Researched 2026-12-05; re-checked 2026-12-14 against HumanWare's Stream 3
user guide v1.7 (see "Re-check" at the end). Issue: #141.

Labels: **HumanWare** (maker's site, FAQ, user guides), **Retailer** (shop spec
copy), **Users** (forums), **Unknown** (goes on the device checklist).
Where sources disagree, both are given.

## 1. The player in one paragraph

A pocket "talking book" player for blind and low-vision users, with a
number-pad keyboard and speech (no screen). It is built for audiobooks
(DAISY, MP3 books, Audible, NLS/Bookshare), but also plays music,
podcasts, text via text-to-speech, and internet radio. Generations: Stream 1
(2008?), Stream 2 (2014?), **Stream 3** (2023?; years unsourced; **HumanWare** guide v1.6 is
Jan 2026, v1.7 posted 2026-09). **Stream 3 is in production** (HumanWare
support page, 2026). **Stream 2:** HumanWare's support page lists only
Stream 3, Stratus, Trek in its navigation, and announced Stream 2 notices in
Nov 2024. Whether it is still sold is **Unknown**; assume discontinued.
**Retailer:** Stream 3 is 16 GB internal, one SD slot, USB-C, Bluetooth,
Wi-Fi, about US$499. Chip: **Unknown**. Popularity: the standard device
for NLS/Bookshare readers; a niche but loyal market. Forum activity is on
AppleVis, not audio forums.

## 2. Connecting to a Mac

- **HumanWare (Stream 3 FAQ + guide):** over USB it shows **two folders on
  the computer: internal memory, and the SD card if present**. The guide
  describes it as **MTP** (Windows Explorer), not mass storage. **Retailer:**
  "supports MTP PC connectivity". So the Stream 3 is **very likely MTP**,
  which QueueSync can't use. **Unknown:** whether it also offers mass storage.
- **HumanWare (Stream 2 guide 4.8):** power the Stream OFF, connect the cable,
  then power on; the SD card appears as a USB drive (mass storage). If it is on
  when connected it only charges. Stream 2 is therefore a mass-storage
  device, SD card only; internal memory is not exposed.
- **HumanWare:** copying with a **card reader is usually faster** than the
  cable and works without the Stream; this is the route QueueSync uses.
- **USB vendor/product IDs, strings, SCSI strings:** **Unknown.** Nothing
  found in usb.ids or forums for any Stream.
- **SD card:** SD/SDHC/SDXC up to **1 TB** (**HumanWare** Stream 3 FAQ); older
  Retailer copy says 32 GB (stale, Stream 1/2). The FAQ says exFAT works so
  no format is needed on Stream 3; FAT32 is the classic format. exFAT
  recommended above 32 GB (**Retailer**). Speed class doesn't matter.
- **HumanWare:** the Stream 2's own format tool labels the card "**VRStream**"
  and recreates the `$VR` folders (Stream 2 guide only; not in the Stream 3
  guide or FAQ). Partition layout:
  **Unknown**.
- **HumanWare:** no Mac support: **HumanWare Companion** (v4.2.20) is Windows
  10+ only. Users on a Mac use a card reader and copy by hand (**Users**,
  AppleVis). Eject on the Mac before reinserting.
- **HumanWare:** large cards with many files scan slowly; the Stream may say
  "No media". Organise into subfolders.

## 3. Folder layout (on the SD card root)

**HumanWare** (guide): inserting a card that isn't write-protected makes the
Stream create the `$VR` folders itself. Names are shown mixed case; the
Stream doesn't require the case. Non-`$VR` folders can coexist. Navigation
goes 8 levels deep under `$VR`; deeper is treated as level 8. Files in the
`$VR` root only show at book level.

| Folder | Holds |
|---|---|
| `$VRDTB` | DAISY, NISO and unprotected EPUB books; one subfolder per multi-file book |
| `$VROtherBooks` | other audio books (MP3 books, any audio); each subfolder is one book; nesting allowed |
| `$VRMusic` | music and playlists; the whole folder is the "All Music" book (genre/artist/album style) |
| `$VRPodcasts` | podcasts; each **file** is its own book; subfolders allowed |
| `$VRText` | text files (txt, html, xml, DOCX, EPUB, brf); each file a book |
| `$VRNotes` | voice notes recorded on the Stream (no subfolders); numbered names |
| `$VRInternetRadio` | saved radio recordings |
| `$VRAudioBkm` | audio-bookmark recordings (1 min); **do not modify** |
| `$VRAudible` | Audible books (**HumanWare** quick start list); AudibleSync only |
| `$VRLabel.txt` (root) | voice label announced on insert, max 50 characters |

Never touch: `$VRAudioBkm`, `$VRNotes`, `$VRInternetRadio`, `$VRAudible`,
any other `$VR*` item (HumanWare warns changing them can cause odd behavior).
**Bookmarks, resume positions and settings live in the Stream's internal
flash, not on the card.** So nothing on the card needs protecting for those.

## 4. Music

- **Formats (HumanWare guide v1.7, Stream 3):** AAC (.mp4, .m4a, .m4b,
  .m4v), AMR-WB+, FLAC, MPEG2, MP3, Ogg Vorbis, Opus, Speex, WAV PCM.
  **ALAC, AIFF, DSD: not listed**, so assume not supported. Sample-rate and
  bit-depth limits: **Unknown**.
- **Tags:** the Stream reads ID3 and MP4 tags only to announce them
  (Where am I x2). It does **not** browse by tags: it browses by folder
  (e.g. genre/artist/album/track, as laid out on disk).
- **Order (HumanWare guide v1.7):** "Folders and files at the same level
  are always displayed alphabetically." Playback runs from the last file of
  a folder into the first file of the next. Paths over 512 characters are
  skipped at scan.
- **Quirks:** music plays in stereo only at normal speed; changing speed
  makes it mono. No AGC on music. Separate bass/treble.
- Library scan, gapless, name-length limits, unshowable characters: **Unknown**
  (the device is speech-only, so characters matter little).

## 5. Playlists

- **HumanWare (Stream 2 guide 1.6):** "Playlists (M3U type only)" on the Music
  bookshelf. Stream 3 guide describes playlists within `$VRMusic` and moving
  between them with keys 4/6; you can't delete one file from a playlist.
- **HumanWare:** HumanWare Companion has a pane that creates playlists in
  `$VRMusic`. Stream 3 FAQ doesn't name the format.
- Path style (relative/absolute), encoding, line endings, `#EXTINF`, limits,
  whether `.m3u8` works, whether the Stream makes its own: **Unknown.**
  Likely relative paths with the file inside `$VRMusic`.

## 6. Album art

Speech-only device, no display. **Unknown / not applicable.** Embedded art
is probably ignored; harmless.

## 7. Audiobooks

- **DAISY** in `$VRDTB`; plain audio books in `$VROtherBooks` (one subfolder
  per book, playback stops at the end of each book).
- **Resume:** per-book position and bookmarks, kept in internal flash
  (several thousand entries; reuses the least recently read book's space).
  No files are written on the card. Bookmarks survive replacing card files.
- Bookmarks 1 to 99998, highlight bookmarks, audio bookmarks.
- **Speed:** separate speed settings for TTS and recorded audio; a beep marks
  normal.
- **`.m4b` and chapter marks: Unknown** (guide never mentions M4B; MP4-AAC
  is listed, chapters are not). Go To Time/Percent work on audio files.
- **Audible:** only via the Windows/Mac "AudibleSync" app; encrypted
  Audible files, not relevant to QueueSync.

## 8. Podcasts

- Own bookshelf, folder `$VRPodcasts` (**HumanWare**). Each file is one book
  with its own position. Playback stops at the end of each file.
- The Stream 3 FAQ says podcast files go in `$VROtherBooks`; the guide says
  `$VRPodcasts`. Both documented, so use `$VRPodcasts`.
- To play episodes in sequence, put them in one subfolder under
  `$VROtherBooks` (one book). Stream downloads feeds itself over Wi-Fi
  (keep 1 to 10 episodes, default 3).

## 9. Video

No video. Audio only (guide says movie audio and concert recordings can go
in `$VRPodcasts`).

## 10. Photos

None.

## 11. Other

- **Text:** `$VRText` (txt, html, xml, DOCX, EPUB, brf) read by text to speech.
  Heading navigation for HTML, XML, DOCX.
- **Lyrics:** none. **Play counts/ratings:** none written. Bluetooth, Wi-Fi,
  internet radio, Wikipedia, NLS BARD, Bookshare, NFB Newsline online.
- **Recording:** MP3, WAV, FLAC voice notes in `$VRNotes` (SD or internal).

## 12. Firmware

- **HumanWare (support page):** current **v1.7.1** (build 5108); older
  archived 1.7.0, 1.6.x, 1.5.x. Dates not given on the page.
- **Update:** over Wi-Fi (prompted), or Companion over USB, or from the SD
  card via a card reader.
- **Read the version:** press Info (key 0); it speaks model, version,
  serial. Custom firmware: none known.

## 13. What this means for QueueSync

- **Stream 3 is MTP** (apparent): the internal storage and card can't be
  reached over USB from a Mac. **Card-reader only**: recognise it by the
  card layout (`$VRMusic`, `$VRDTB`, `$VROtherBooks`, `$VRPodcasts`),
  or by the "VRStream" volume label.
- Content kinds on: music (MP3, AAC, FLAC, Ogg, WAV; **not ALAC**, so
  Apple Music's lossless files must be skipped or transcoded), audiobooks
  (as plain MP3/M4A folders under `$VROtherBooks`; one folder per book),
  podcasts (`$VRPodcasts`). Off: video, photos, lyrics, art, counts.
- Music layout: write under `$VRMusic/Artist/Album/` and keep the first
  folder level meaningful. Zero-pad track numbers in file names.
- Playlists: `.m3u` in `$VRMusic`, relative paths (a guess to verify).
- Stream 2 (mass storage over USB when powered off; SD only) could share
  one definition; Stream 1 too. Stratus and Trek (below) probably also use
  the `$VR` layout.
- Do not create `$VR` folders on a card that isn't a Stream card; or ask.
- Never touch `$VRAudioBkm`, `$VRNotes`, `$VRInternetRadio`, `$VRAudible`, `$VRLabel.txt`.

## 14. Device checklist

1. Plug a Stream 3 into a Mac: does it show as MTP (nothing mounts) or
   mass storage? `system_profiler SPUSBDataType` for IDs and strings.
2. Same for a Stream 2 (powered off before plugging in).
3. Card file system the Stream formats (FAT32 vs exFAT), partition table,
   volume name.
4. Does `.m4a` AAC play? ALAC? `.m4b` with chapters?
5. Sort order of files and folders (name, track number, tag?).
6. Playlist: create one with Companion, look at the `.m3u` it writes;
   test relative paths, `.m3u8`, UTF-8, `#EXTINF`.
7. Max sample rate/bitrate; gapless.
8. Is `$VRPodcasts` or `$VROtherBooks` right for dropped-in podcasts?
9. Does the Stream rescan a card after a Mac writes it? Time for 5,000 files.
10. SCSI strings, if mass storage is available.

## 15. Sources

https://www.humanware.com/support-training/victor-reader-stream-3-faq/
https://www.humanware.com/support/victor_reader_stream_3/
https://www.humanware.com/wp-content/uploads/2024/11/Victor-Reader-Stream-User-Guide.html
https://www.humanware.com/wp-content/uploads/2024/11/Victor-Reader-Stream-4.8-User-Guide-6.html
https://www.humanware.com/wp-content/uploads/2026/02/EN-UG-Stream-V1.6.docx (not readable by the fetch tool)
https://lssproducts.com/victor-reader-stream-3rd-generation
https://www.humanware.com/newstream (Stream 1 specs)
https://www.applevis.com/forum/macos-mac-apps/transfering-books-using-victor-reader-stream-first-generation-mack
https://bookshare.org/cms/help-center/human-narrated-audiobooks/VictorReader

## 16. Re-check and decisions (2026-12-14)

A Sonnet verifier read HumanWare's Stream 3 user guide v1.7
(`https://www.humanware.com/wp-content/uploads/2026/09/EN-UG-StreamV1.7.docx`,
the newest English guide on the support page), the FAQ and the Stream 2
guide 4.8; the key lines were spot-checked.

- **Confirmed:** MTP over USB-C; the `$VR` bookshelf names (case not
  required); one subfolder per book in `$VROtherBooks`; each file in
  `$VRPodcasts` its own book with its own place and bookmarks; 8 folder
  levels; playlists in the root of `$VRMusic`; SD cards up to 1 TB; exFAT
  needs no formatting; firmware 1.7.1.
- **Corrected:** `.m4a`, `.m4b` and Opus are listed; play order is
  alphabetical; "VRStream" is a Stream 2 label.
- **Not stated:** where bookmarks and places are stored (section 7's
  "internal flash" is unverified); the playlist format on the Stream 3 (the
  guide says only "a text file"; the Stream 2 guide says M3U only); M4B
  chapters; `$VRInternetRadio` (not in v1.7); USB IDs; Mac `._` files.
- **FAQ vs guide on podcasts:** not a contradiction. The guide's Saved
  Podcasts bookshelf is `$VRPodcasts`; the FAQ adds that podcasts in one
  `$VROtherBooks` subfolder play in sequence.

**Decisions (the maintainer):** Stream 3 only, the Stream 2 left out;
card reader only, chosen by hand in the setup sheet (no recognition by the
`$VR` folders); music, audiobooks and podcasts on in `$VRMusic`,
`$VROtherBooks` and `$VRPodcasts`; playlists on as relative `.m3u` at the
top of `$VRMusic`, with an app note (format named only for the Stream 2);
no covers or photos. Device checks: DEVICE_CHECKS §35.
