# Snowsky Echo Mini, Echo and Disc (stock firmware): research notes

Checked 2026-12-04 for "Snowsky Echo Mini player" (#33) and "Snowsky Disc
and Echo players" (#37). No one on the project has a Snowsky player, so
every fact here is 🔶 until a device check. Snowsky is FiiO's budget
brand. No definitions yet: this note is the research only.

## Strongest sources

FiiO's own firmware changelogs on its forum:

- Echo Mini: https://forum.fiio.com/note/showNoteContent.do?id=202501210934383987154
- Echo: https://forum.fiio.com/note/showNoteContent.do?id=202602051101498161611
- Disc: https://forum.fiio.com/note/showNoteContent.do?id=202601311712087234434
- Manual index (quick start guides only, no full manuals; read
  2026-12-04, see "Quick start guides" below):
  https://forum.fiio.com/note/showNoteContent.do?id=202105201631166296804

## The three players differ underneath

| | Echo Mini | Echo | Disc |
|---|---|---|---|
| Chip | Rockchip RKnano (echopod `docs/hardware.md`) | Rockchip RKNanoD (HiFi Oasis) | Ingenic X2000, Linux (HiFi Oasis) |
| Built-in memory | 8 GB (512 MB model too) | 4 or 8 GB (FiiO spec) | conflicting: FiiO's product page says 8 GB, its spec page and HiFi Oasis none |
| Card | microSD up to 256 GB | microSD up to 256 GB | microSD up to 2 TB |
| Track limit | 8,192 | 8,192 | none stated |
| Latest stock firmware | V5.0.0 (2026-12-04) | V3.0.0 (2026-12-04) | V2.57 (2026-09-11) |
| M3U added | V4.0.0 (2026-10-24) | V2.0.0 (2026-10-30) | V2.40 (2026-08-24), import and export |

Different version numbers and chips: the Disc is a separate firmware
line. The Echo Mini and Echo are both Rockchip RKnano-family and behave
alike (same track limit, same file-name sorting), but no source says they
share firmware.

## Connecting

- USB storage: two drives on a Mac, built-in memory and the card
  (HiFi Oasis Echo Mini review; echopod docs name the Echo Mini's built-in
  drive "ECHO MINI"; the my-echo sync app calls the Echo's "ECHO").
- Echo Mini V2.4.0: on connect it asks USB DAC mode or data transfer
  mode. Connect steps must say to choose data transfer.
- Disc: a PC storage mode exists (V2.21 fixed files being deleted while
  copying in it). FiiO's FAQ (2026-01-13): Settings → Working Mode →
  **Storage Mode**, then connect; the Mac sees the card as removable
  storage; swipe right to leave Storage Mode, then unplug. The working
  modes are Pure Music, USB DAC, USB AUDIO and Storage. The connect steps
  now say this (they said to keep Pure music mode and choose storage if
  asked). The 2025 quick start guide names only Pure music and USB DAC
  modes, so older firmware may lack Storage Mode.
- **USB identity: unknown** for all three (only the Echo Mini's maskrom
  ID `2207:262d`, which isn't normal use). No signature: chosen by hand.
- File system: FAT32 or exFAT on the card (echopod reads both; my-echo
  says Echo FAT32, Disc up to 2 TB which needs exFAT). Format in the
  player is the users' usual advice.
- Copying is slow (about 5 MB/s, USB 2.0); reviewers suggest a card reader.

## Music

- Formats, from FiiO's own spec pages and FAQs (read 2026-12-07; the
  2026-12-04 note had them from HiFi Oasis):
  - Echo Mini and Echo: DSD64/128/256, WAV, FLAC, APE, MP3, OGG, M4A,
    WMA; SACD and DTS not supported. **No ALAC**; the Echo's FAQ says
    "Aiff not supported". QueueSync's set: MP3, AAC, FLAC and WAV
    (#129: their Apple Lossless songs become FLAC).
  - Disc: **Apple Lossless**, AIFF, FLAC, WAV, APE, WMA Lossless, DSD
    (dsf, dff, ISO), MP3, OGG, WMA, AAC. So the Disc now plays all five
    and FLAC (it had MP3, AAC and WAV, from HiFi Oasis).
- File order: the Echo and Echo Mini list and play files by file name
  ("03 Title.flac"); Echo V3.0.0 and Echo Mini V5.0.0 sort by name.
  QueueSync's track-numbered file names fit this.
- Library: Echo Mini's library is refreshed by hand (File Browser →
  refresh media library, 30 s to minutes; HiFi Oasis). The track list
  shows file names, not titles.
- Tags: unsupported ID3 frames (GEOB, PRIV) can make the Echo Mini show
  "unknown" artist and album (Mp3tag forum). Covers on the Echo didn't
  show with ID3v2.4, did with v2.3.

## Covers

- Square JPEG only, 500 or 600 px (Mp3tag forum, Echo Mini). my-echo
  writes 600×600 baseline JPEG + `folder.jpg` for the Echo, 1000×1000
  (≤ 1.35 MB) for the Disc; unsourced.
- Disc V2.57 fixed "external cover art" not showing: the Disc reads cover
  files, not just embedded art. FiiO's Disc FAQ and spec page confirm
  both: embedded up to JPG 3800×3800 (BMP, PNG 1024×1024), external up to
  JPG 3800×3800 (BMP, PNG 512×512), at most 1.35 MB. They don't name the
  external file, so `folder.jpg` still comes from my-echo alone.
- FiiO on the Echo: no PNG covers, none on DSD files, and cover art is
  one of the Music settings' interface styles (turn it off to get the
  Tape screen back). FiiO on the Echo Mini: cover display is turned on
  in the music settings (from FW1.4.0). Neither says "embedded only":
  that still rests on the Mp3tag forum.
- So the Echo Mini and Echo have `albumCovers` with `style: embedded`
  (#111, docs/PLAYERS.md §5.1.1): 500 px on the Echo Mini (the forum's
  lower size), 600 px on the Echo (my-echo's). Covers are resized keeping
  their shape, so a cover that isn't square may not show on the Echo Mini.
  To check on a device (🔶).

## Playlists

- All three read M3U on current firmware (changelogs above). Before that,
  none did (HiFi Oasis review, EchoList, FiiO forum).
- **How they must be written is not documented**: folder, path style,
  `.m3u` vs `.m3u8`, encoding. The my-echo app writes `D:\`-style
  absolute paths with backslashes for the Echo and Echo Mini family and
  relative `/` paths in `Playlists/` (`.m3u8`) for the Disc, but cites no
  source. On the Echo, M3U files are opened from the File Browser.
- Disc: a user reports the playlist plays in file-name order, not the
  M3U's order (note.com changelog summary; version not stated).
- So: playlists stay off until a format is found or checked.

## Hidden files

- Echo Mini firmware 1.46 shows hidden files in the folder browser
  (issue #33), so `.queuesync` would show there.
- my-echo: deleting macOS `._*` and `.DS_Store` files fixes "Format not
  supported" errors and database scan crashes. Not confirmed by FiiO,
  but QueueSync must not leave `._` files on these cards.

## Audiobooks and podcasts

- No audiobook mode, per-file resume or audio bookmarks on stock (the
  Echo's bookmarks are for text e-books). Disc V1.86 remembers the
  playing position with Resume off; Echo Mini remembers it from
  Favorites. Neither keeps a place per book: audiobooks and podcasts off.

## Third-party firmware

- EchoPod (github.com/BasilSkyWalk/echopod): GPL replacement firmware
  for the Echo Mini, 171 stars, 535 commits, "tested on one player".
  Installed by copying `HIFIEC90.IMG` to the top of the built-in drive.
  Reads M3U anywhere, Audiobooks and Podcasts folders. A candidate under
  the popular-firmware bar (#72); not part of #33.
- Disc: diskOS / DiskOS Disco listed by HiFi Oasis; not looked into.

## Quick start guides

Read 2026-12-04. The PDFs are scanned images with no text. Echo Mini
(2025 edition, 6 English pages), Echo (2026) and Disc (2026, model
F5381D). They settle less than hoped:

- Nothing on USB identity, playlists, M3U, folders, formats or covers.
- Echo Mini and Echo: "File browser: check files in the local storage
  and microSD card", so both have built-in storage as well as the card.
  "Playlist" in their menus is the music library by category, not M3U.
  Neither guide mentions the USB DAC or data transfer question; the Echo
  Mini guide predates V2.4.0, which added it.
- Disc: "Pure music mode" (the default) and "USB DAC mode" are chosen
  in Settings → Working Mode, not asked on connect. Pure music mode
  says to insert a microSD card and update the music library, and the
  guide names no built-in storage, which fits card only. The Disc also
  has Wi-Fi, for firmware updates over the air.
- Libraries: the Disc's guide says to update the music library after
  adding a card; the Echo guides don't say how theirs refresh.

## Maker's documents (read 2026-12-07)

FiiO publishes no full manual for any of the three. Re-read: the quick
start guides, **rendered as images** this time (Echo 2026 and Disc 2025
read whole; Echo Mini 2025 menu page), from
`fiio-instruction.fiio.net/快速入门/…` (Echo Mini: `2025/ECHO MINI.pdf`;
FiiO's forum manual index was refused by the sandbox's network filter).
New: FiiO's spec pages (https://www.fiio.com/echomini_parameters,
…/echo_parameters, …/DISC_parameters) and FAQs (…/echomini_faq,
…/ECHO_faq and its articles, …/DISC_faq and its articles).

- **Quick starts:** confirm the note above; nothing on formats, covers,
  playlists or USB identity.
- **Formats:** now FiiO's own (see Music). Echo Mini and Echo: no ALAC,
  no AIFF, so FLAC-first (#129) stands. **Disc: all five and FLAC**:
  definition corrected.
- **Covers:** see Covers. Embedded covers (#111) on the Echo Mini and
  Echo still rest on users' reports; FiiO adds that cover display must
  be on (Echo Mini) and that PNG art doesn't show (Echo). Disc: embedded
  and external, JPG up to 1.35 MB; the 600 px `folder.jpg` fits.
- **Disc connecting:** Storage Mode, as in Connecting. Definition and
  Help page corrected.
- **Disc library:** scans by itself when a card is put in; Settings →
  Update Music Library → Update Now, or set it to update automatically.
  Library step corrected.
- **Disc storage:** still conflicting, now within FiiO. The spec page
  lists only the microSD card (up to 2 TB) and the FAQ says the computer
  sees "the TF card"; the product page says "Built-in 8GB memory,
  support 256GB external TF card" (the Echo's numbers, likely copied).
  The connect step keeps "if it shows two, QueueSync uses the card".
  Firmware notes say FAT32 or exFAT cards (NTFS not yet).
- **Echo / Echo Mini storage:** Echo 4 or 8 GB built in (spec page);
  Echo Mini's firmware goes on its "internal memory" (FAQ), size not on
  its spec page. Cards up to 256 GB, no NTFS. Formatting resets the
  drive's name until a restart (both FAQs).
- **Audiobooks:** the Disc's Resume Mode (Position or Track) is one
  place for the whole player, not per book: still off.
- **Gaps:** USB identity, playlist folder and path style for all three;
  the Disc's external cover file name; whether the Echo Mini and Echo
  read cover files. None is in any FiiO document.

## Sources

- HiFi Oasis: Echo Mini review (2025-11-15, updated 2026-01-29), Echo
  and Disc database pages (checked 2026-11-30).
- FiiO changelogs above; FiiO Disc page (https://fiio.com/DISC); FiiO
  forum user posts (2025-11-11 Echo Mini, 2026-03-18 Disc at V1.65).
- note.com Disc changelog summary (machine-translated).
- Mp3tag forum: threads 71000 and 70918.
- GitHub: purpleturtle21/echo-list, BasilSkyWalk/echopod (+ docs),
  baardove/my-echo (0 stars; its numbers are unsourced).
- FiiO quick start guides (Echo Mini, Echo, Disc), from the manual
  index above; FiiO spec pages and FAQs, read 2026-12-07 (see Maker's
  documents).
- Headfonia's Echo review refused automated reads (403).
