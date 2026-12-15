# SanDisk Clip Sport Plus, Clip Sport, Clip Jam (stock firmware): research notes

Checked 2026-12-05. For "SanDisk Clip Sport Plus, Clip Sport and Clip Jam on stock firmware" (#80). No one on the project has
one, so every fact is 🔶 until a device check. Stock SanDisk firmware only;
Rockbox on the Clip+ / Clip Zip is in [ROCKBOX_CLIP.md](ROCKBOX_CLIP.md)
and not repeated here. Defined 2026-12-14 as `sandisk.clip-sport-plus`,
`sandisk.clip-sport` and `sandisk.clip-jam` (see "Re-check and
definition" at the end).

## Strongest sources

- Clip Sport Plus manual (2018), full text: https://manualsnet.com/western-digital/clipsport-plus
- Clip Sport manual (2016): https://manualsnet.com/western-digital/sandisk-clip-sport
- Clip Jam manual (2015), page by page: https://www.manualslib.com/manual/935500/Sandisk-Clip-Jam.html
- SanDisk forum, Sport Plus firmware 2.18 notes and install steps:
  https://community.sandisk.com/t/sandisk-clip-sport-plus-firmware-2-18-download-and-installation-instructions/73602
- SanDisk forum, Sport Plus support page (KB index: file types a_id 14130,
  M3U playlists a_id 14337): https://community.sandisk.com/t/sandisk-clip-sport-plus-support-information-page/73496
- Wikipedia, "SanDisk portable media players" (firmware versions, card slots).
- Forum posts (`community.sandisk.com`, the old `forums.sandisk.com` links
  redirect there) are user reports, mostly 9–13 years old; replies often
  didn't load, so only first posts were read.

The KB articles themselves (kb.sandisk.com) no longer load (certificate
error) and the Wayback Machine is blocked here, so KB facts are second-hand.

## Popularity

- Discontinued: CDW lists the 32 GB Clip Sport Plus as discontinued
  2024-06-17 and the 16 GB on 2020-10-29 (CDW pages 7458990 and 5848549,
  seen in search results only; the pages return 403). Wikipedia: the Clip
  Sport was discontinued late 2018. No SanDisk end-of-life notice found.
- Still in 2026 guides: the Clip Sport Plus is "Best cheap MP3 player" in
  androidexperto.com's "best MP3 players of 2026" (published 2026-05-23).
  Clip Jam and Clip Sport not seen in 2026 guides.
- Used base: Best Buy's blue Clip Jam page shows about 3,500 reviews (search
  result); the SanDisk forums have years of threads for all three. No
  sales figures found.
- Verdict: Sport Plus is the one still recommended and the likeliest to be
  owned; Jam and Sport are a large but ageing used base; Clip+ / Clip Zip
  owners who sync files mostly use Rockbox (already covered).

## Hardware and connection

| | Clip Sport Plus | Clip Sport | Clip Jam |
|---|---|---|---|
| Built-in memory | 16 GB (manual); a 32 GB model too (CDW, 2026 guide) | 4, 8, 16 GB (manual) | 8 GB (manual) |
| Card slot | none (Wikipedia) | microSDHC up to 32 GB, 40 GB total (manual); a user runs 64 GB "formatted inside the sport" | microSDHC up to 32 GB, 40 GB total (manual p. 25) |
| Latest firmware | 2.18 (official thread); Wikipedia says 2.20.B01; a forum post links 2.24 (search summary only) | 1.43 (forum thread title, Wikipedia) | 1.16 (Wikipedia) |
| USB mode | MSC only: no USB Mode menu, unlike older Clips (Linux thread 224936); manual: Linux "mass storage class only" | MSC only (forum reports); manual: Linux "mass storage class only" | no MTP (forum thread 71347, fw 1.03) |
| Drive name | `SPORT PLUS` (manual, Windows and Mac) | `CLIP SPORT` (manual) | `CLIP JAM` (manual p. 11); the card is a second removable disk (p. 22) |
| USB vendor:product | `0781`:? (SCSI "SanDisk Clip Sport Plus", Linux dmesg) | `0781`:? | `0781`:? |
| File system | FAT32, partition type "W95 FAT32" (Linux thread) | not stated; format the card in the player | not stated |

USB product IDs: not in usb.ids for these three. Search summaries named
`0781:74e7` (Clip Sport) and `0781:d001` (Sport Plus) but the pages behind
them couldn't be found or opened: leads only, not facts.

Sport Plus on Linux: one user had to rewrite the unchanged partition table
before it mounted (thread 224936). Not seen on Mac reports.

Firmware updates (Sport Plus): copy `upgrade.hex` to the player's root,
disconnect, the player updates and powers off (2.18 thread).

## Music

- Formats, Sport Plus (KB 14130 via search summary): MP3, WMA (DRM-free),
  AAC/M4A "files up to 15 mins in length", FLAC (16-bit), WAV, Ogg Vorbis,
  Audible AA/AAX. Users say Vorbis doesn't play. 2.09 fixed "long .m4a
  songs" and 2.02 "lossy M4A playback" (2.18 thread).
- Clip Sport (forum list): AA, AAC, FLAC, MP3, Ogg Vorbis, WAV, WMA (DRM-free).
- Clip Jam (manual p. 5): MP3, WMA (no DRM), AAC (DRM-free iTunes), Audible.
  WAV and FLAC are not listed in the manual; Wikipedia's table gives FLAC.
- **ALAC and AIFF: not listed anywhere** for any model. QueueSync's safe
  set: MP3, AAC (short files on the Sport Plus), and WAV except on the Jam.
- Folders: music goes in `Music` (all three manuals); any subfolders.
- Library: by tags (Artists, Albums, Songs). Albums come from the Album
  tag, not folders (Clip Sport forum post 68286). Card content needs
  "Build database?" from the Card menu (Sport manual) or "Refreshing your
  media" (Jam p. 25).
- Order: songs listed alphabetically; the manuals advise names of 16
  characters or fewer "or use ID3 tags" to sort correctly. Sport Plus 2.09
  fixed "track-number sorting". A Jam user saw an audiobook folder play
  out of order with track numbers set (thread 71374).

## Covers

- Sport Plus and Sport manuals: maximum 480 × 480, 450 KB; added through
  Windows Media Player (embedded or WMP's art). Jam: not read.
- Users report `folder.jpg` in the album folder works on the Sport Plus,
  about 200 × 200 (search summaries of forum threads; not opened). A Clip
  Sport user saw 480 × 480 art hang the player (thread 68216).

## Playlists

- M3U only (KB 14337 as quoted in thread 71506; Sport Plus, Sport and Jam
  manuals). The manuals: store the playlist "in the same directory as the
  files in the playlist", then copy that folder into `Music`.
- Users say it's looser: playlists in a `Playlist(s)` folder with
  relative `..\Music\…` paths (71506, Jam); on the Clip Sport, root-based
  `\Music\…` paths work and `.m3u` files are found "just about anywhere",
  including on the card (68286).
- Clip Sport (68286): CR+LF line endings needed; looks like Windows-1252,
  not `.m3u8`/UTF-8; missing files are dropped silently; one user says
  omitting `#EXTM3U` skips the first song, others say `#EXTM3U` causes
  problems. Playlists show only under Music › Playlists; opened from
  Folders they give "File format not supported" (search summary, Jam).
- Mixing card and built-in memory in one playlist: reported not to work.
- GoList: up to 3 on-device lists of 100 songs (Sport Plus manual); not files.

## Audiobooks and podcasts

- Books menu: Audiobooks (A–Z) and Podcasts (newest to oldest) (Sport Plus manual).
- Folders: Sport Plus manual says `Audiobooks`; Audible files go in
  `Audible` (Sport and Jam manuals). A Sport Plus user's podcasts land in
  `PODCASTS` (thread 224936); a Clip Sport user calls it `Podcasts` (68698).
  The player creates its folders on a newly formatted card (forum reports).
- Resume: stopping a book makes a `.pos` file beside it, "not a playable
  file", seen only in folder view (Sport Plus and Sport manuals). A forum
  answer says one resume point per file in the Podcasts or Audiobooks
  folders (search summary). Chapter Skip setting keeps the place or not.
- Problems: a Clip Sport `Podcasts` folder left with one garbled `.POS`
  file after long episodes (68698); Sport Go users see books and podcasts
  lumped together; Sport users say podcast resume is a Sport Plus feature
  (68675). Audible: `.aax` from Sport Plus 1.10.
- Grouping of podcast episodes into shows (folder or Album tag): unknown.

## Hidden files

- The player writes `.pos` files and library files (an `M3U.LIB`, a
  database) itself (manuals; 68286).
- On the older Clip/Clip+, Mac `._*` files were listed as songs that
  won't play (SanDisk forum threads, search summary). Not checked for
  these three.

## Clip+ and Clip Zip on stock (brief)

- USB mode setting Auto Detect / MTP / MSC, Auto Detect default (Clip+
  manual, search summary). usb.ids: Clip+ `74d0` MTP, `74d1` MSC; Clip Zip `74e5`.
- Formats: Clip+ stock has no AAC; Clip Zip adds it (Wikipedia). Last
  firmware Clip+ 01.02.18, Clip Zip 01.01.21 (Wikipedia).
- M3U in MSC mode: relative paths, unreliable (Clip Zip thread 29045,
  one playlist worked in the root).

## Open questions for a device check

1. USB product IDs for all three; whether the Sport Plus mounts on macOS
   without the partition-table fix.
2. Exact folder names and case on a fresh player (`Podcasts`/`PODCASTS`, `Audiobooks`, `Audible`, `Playlists`).
3. Playlists: relative `..\` paths from a `Playlists` folder vs same-folder rule; `#EXTM3U`; UTF-8 names; CR+LF.
4. ALAC, AIFF, AAC over 15 minutes, WAV on the Jam.
5. Track order in an album: track tag or file name; how podcast shows are grouped.
6. Covers: `folder.jpg` vs embedded, size limits.
7. Do `._*` files show; does `.queuesync` show in Folders?
8. exFAT or FAT32 only on cards over 32 GB (Sport, Jam).

## Not read

SanDisk KB articles (cert error), the Wayback Machine (blocked), the
English manual PDFs on downloads.sandisk.com and manuals.plus/manualmachine
(403), CDW pages (403), forum replies that didn't load, the Clip Jam
manual pages on covers and Settings.

## Re-check and definition (2026-12-14)

Re-checked against the Sport Plus and Sport manuals (manualsnet, opened),
the Jam manual (manualslib, only pp. 5, 8–11, 13–14, 16–20, 22–25 and 32
loaded) and SanDisk's forum. Corrections to the notes above:

- **Formats.** The Sport Plus manual lists none; its list above comes only
  from KB 14130 as quoted in search results (the "up to 15 mins" AAC limit
  and 16-bit FLAC included). The Sport manual lists MP3, WMA, Ogg Vorbis,
  FLAC and AAC, not WAV; a forum list adds WAV. The Jam manual lists MP3,
  WMA, AAC and Audible only. A Sport owner saw AAC songs over 17 minutes
  skipped (thread 68333).
- **Subfolders** in `Music`: only a Jam owner's report; the Sport Plus and
  Sport manuals don't say.
- **Audiobooks.** The Sport and Jam manuals say Books plays only Audible
  books, from `Audible`. Only the Sport Plus manual names `Audiobooks`.
- **Podcasts.** Sport: A–Z; Jam: newest to oldest; Sport Plus: not
  confirmed. The Sport Plus and Sport manuals both describe `.pos` resume
  files; forum posts: one resume point per file in Podcasts or
  Audiobooks, none in Folders. A Jam owner says it doesn't keep the place
  in books (thread 71485, title only).
- **Covers.** 480 × 480 and 450 KB confirmed for the Sport Plus and Sport;
  not found for the Jam. `folder.jpg` rests on owners only.
- **Thread 68286** supports CR+LF, Windows-1252 and `\Music\…` paths, but
  not the `M3U.LIB` or "Build database" claims (Build database? is in the
  Sport manual, for the card).
- **Firmware.** Sport Plus 2.18 is the highest on a SanDisk page; Jam 1.16
  is Wikipedia only (forum threads reach 1.15).
- **Format menu:** the Sport Plus manual's contents list Settings › System
  Settings › Format.

The definitions, all 🔶 and chosen by hand (no USB IDs confirmed), FAT32,
music in `Music`, playlists ❓ (SanDisk's same-folder rule), photos ❌:

- **Clip Sport Plus:** one `disk` drive known by `SPORT PLUS`; MP3, AAC,
  FLAC (16-bit), WAV; covers inside at 400 px; audiobooks in `Audiobooks`
  (flagged past 15 minutes) and podcasts in `Podcasts`.
- **Clip Sport:** Built-in (`CLIP SPORT`) and Card; MP3, AAC, FLAC; covers
  inside at 400 px (an owner saw 480 px hang it); podcasts in `Podcasts`;
  audiobooks ❌ (Audible only).
- **Clip Jam:** Built-in (`CLIP JAM`) and Card; MP3, AAC; covers ❓ (not in
  the pages read); audiobooks ❌ (Audible only); podcasts ❌ (owners: no
  place kept).

**Review (2026-12-14).** The maintainer kept every choice above and added
two app notes: the Sport Plus's formats (only a SanDisk help page seen as a
search snippet) and the Sport's podcasts (folder name from owners only).

## Audiobooks and podcasts (re-check 2026-12-14, #183)

The rule changed: audiobooks or podcasts are on when the maker mentions
them, even if the player keeps no place; Audible-only mentions don't count.

- **Clip Jam, podcasts:** SanDisk's manual (clipjam-um.pdf, Chapter 6
  Books) lists episodes newest first and saves the place in a `.pos` file.
  So podcasts are on, in `Podcasts` (the folder name comes from the other
  Clips, so the Podcasts tab says it's untested). Owners still say it
  doesn't always keep their place.
- **Clip Sport, audiobooks:** the manual defines an audiobook as "a
  recorded book in .mp3 format" but says the player is only compatible
  with Audible books, and its steps use only the `Audible` folder. The
  maintainer ruled it Audible-only: stays off.
- **Clip Jam, audiobooks:** Audible only. Stays off.
