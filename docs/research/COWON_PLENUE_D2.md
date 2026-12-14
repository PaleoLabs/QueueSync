# Cowon Plenue D2 (stock firmware): research notes

Checked 2026-12-05 for "Cowon Plenue D2 player" (#43). No one on the
project has a Plenue D2, so every fact here is 🔶 until a device check.
Not Android: Cowon's own touch-screen system. Shows up as USB storage.
Defined 2026-12-14 as `cowon.plenue-d2` (see "Re-check and definition"
at the end).

## Strongest sources

- Plenue D2 user manual (Cowon's, mirrored):
  https://www.manualslib.tech/guide/548746/cowon-plenue-d2-portable-music-player-manual.html
- Cowon's own sites (global.cowon.com, www.cowon.com, cowonglobal.com)
  **do not resolve** (DNS failure, 2026-12-05). No official firmware page
  or spec page could be read.
- Head-Fi "Cowon Plenue Playlist Quick Guide" (2021-01-15):
  https://www.head-fi.org/threads/cowon-plenue-playlist-quick-guide.952320/post-16419074
  (read only through search excerpts: Head-Fi blocks fetching)
- Head-Fi "Playlist users be warned" (Plenue R):
  https://www.head-fi.org/threads/playlist-users-be-warned-my-first-impression-of-the-plenue-r.886978
- libmtp bug 1901 (Plenue D3 USB descriptor): https://sourceforge.net/p/libmtp/bugs/1901/
- bliss blog, Cowon album art (2019-05-14):
  https://www.blisshq.com/music-library-management-blog/2019/05/14/cowon-album-art/
- What Hi-Fi review (2019-04-01): https://www.whathifi.com/reviews/cowon-plenue-d2

## Hardware

| | Plenue D2 |
|---|---|
| Chip / OS | Cowon's own firmware; SoC not stated anywhere read. Dual Cirrus CS43131 DAC (manual). One Russian review (iphones.ru) says it runs "a refreshed Rockbox"; nothing else supports that, treat as wrong |
| Built-in memory | 64 GB, less in use (system area); keep 100 MB free (manual) |
| Card | microSD (SDXC); cards of 64 GB or more must be formatted FAT32, 32 KB clusters (manual). Max size not in the manual; What Hi-Fi says 128 GB; an iphones.ru reviewer mentions cards over 256 GB |
| File limits | built-in 8,000 files / 4,000 folders; card 16,000 files / 8,000 folders (manual) |
| Screen | 2.8" touch, 240×320 (manual) |
| Latest stock firmware | 1.02 per a 2021 Head-Fi post ("stopped on v. 1.02"); date unknown, not confirmed |
| Released | early 2019 (reviews from 2019-02/04); about $300 / £259 |

Shared firmware: the D3 looks like the same UI family (the playlist guide
tested one card on both; D3 firmware 1.0.0 had an m3u/cue bug the D2's
latest did not). Not shown to be the same firmware. The Plenue 1 has a
"USB Mode: MSC/DAC" setting; the D2 manual names none.

Status: Cowon's sites are down, Head-Fi users say Cowon stopped making
DAPs and that Cowon's Amazon store no longer lists them; retailers list
several Plenue models as discontinued. No official statement found.
Treat the D2 as **used-market only**, with no firmware support.

## Connecting

- Connect the Micro USB cable, then hold power to turn it on; "The
  connection image appears" on screen (manual). No mode menu described.
- **USB mass storage.** The manual says macOS and Linux get "simple file
  transfer" only (a drive). No MTP mentioned for the D2. The D3 shows as
  mass storage (SCSI, bulk-only) and libmtp says it is not MTP (bug 1901).
- Two drives appear: built-in and card. **Drive names unknown.**
- **USB identity unknown.** Vendor is Cowon `0e21`. The D3 is
  `0e21:0a12` (bug 1901). usb.ids lists no Plenue product. The D2's
  product ID is not given anywhere read.
- File system: FAT32 (manual, for 64 GB+ cards). A Head-Fi owner says
  exFAT "is not recognised". Built-in drive's format not stated.
- Firmware updates: copy the file to the built-in drive's root, eject,
  power on (manual).
- USB DAC: sources disagree (iphones.ru yes; Headfonia "no USB-DAC").

## Music

- Formats (manual): DSD (DFF, DSF, ISO), FLAC, WAV, AIFF, ALAC, APE, MP3,
  WMA, OGG. **AAC is not listed.** A Cowon B2 report says ALAC .m4a plays
  but AAC-LC may not. QueueSync's safe set: MP3, WAV, ALAC, AIFF; AAC
  off until checked.
- Browse by folder, favorites, all tracks, artist, album, genre, year,
  new files, playlists (manual).
- Library: a database on the player, refreshed after a card goes in, and
  by Settings > System > "Database update" (manual). Whether it rescans
  after USB disconnect is unknown. Large cards are slow to scan (iphones.ru).
- File order inside a folder (name or tag track number): unknown.
- Lyrics: LRC and LDB (manual).

## Covers

- Embedded art works; a separate `cover.jpg` / `cover.png` in the album
  folder also reported to work (bliss, from forums; a Head-Fi Plenue D
  owner says `cover.jpg`). Another Plenue D owner says folder art does not
  work, only embedded. Conflicting.
- Size: "no larger than 800x800" and "below 400-500KB" (bliss, forum
  advice, not Cowon). Run Database update after changing art.

## Playlists

- The manual only says "View the playlists"; no file format given.
- Cowon support (quoted on Head-Fi) says Plenue supports `.cue` and
  "partial extended m3u", and the m3u's files "should exist in the same
  folder", which is why Cowon says it doesn't officially support m3u.
- Head-Fi guide: start with `#EXTM3U`; Windows backslash paths, relative
  to the playlist's folder; spaces fine, no quotes. Correct files appear
  under Playlists, not as files. The D2 on latest firmware played them.
- Plenue R thread: one user used a single leading backslash, no relative
  paths; Cowon support told another the R supports only CUE.
- M3U8, PLA, encoding (UTF-8 vs ANSI), and playlists in a separate
  folder: unknown. So: playlists "maybe", one m3u per album-ish folder
  with relative backslash paths, until a device check.

## Audiobooks and podcasts

- Settings > Music > "Resume" resumes the last track at power on
  (manual). No bookmarks or per-file positions documented. Speed
  50–150% with pitch correction (manual). Off until checked.

## Hidden files

- Nothing found on `._*` or `.DS_Store`. "Browser" mode shows all stored
  files except the System folder (manual), so `._*` and `.queuesync` likely
  show there. Whether `._*` files confuse the database: unknown.

## Third-party firmware

- None came up in any source read (not searched for separately). Rockbox
  is not known to run on any Plenue; not checked against its list.

## Open questions for a device check

1. USB product ID and both drive names on a Mac.
2. Built-in drive file system; does the card read exFAT at all?
3. AAC (.m4a) play or skip? ALAC .m4a?
4. M3U: path forms (relative, `\`-rooted, `/`), M3U8, encoding, can
   playlists live in their own folder, on the card as well as built-in?
5. Covers: `cover.jpg` vs `folder.jpg`, size limits.
6. Track order in a folder; does the database rescan after eject?
7. `._*` files: shown, or break the scan?
8. Resume: per file position or last track only?
9. Latest firmware version and date (Cowon's pages are gone).

## Not read

Cowon's own sites (DNS failure); all Head-Fi pages (bot check), only
search excerpts used; Headfonics and Headfonia reviews (403); the full
manual PDF; firmware archives.

## Re-check and definition (2026-12-14)

Re-checked against the manual's mirrored text (opened) and reviews.
Cowon's sites still fail DNS; Head-Fi still serves a bot check.

- Manual confirmed: 64 GB built in plus microSD SDXC; cards of 64 GB or
  more "must be formatted using an FAT32 formatting tool" with 32 KB or
  larger clusters; Mac and Linux get "simple file transfer" only; formats
  DSD, FLAC, WAV, AIFF, ALAC, APE, MP3, WMA, OGG; file limits; Resume of
  the last track at power on; speed 50–150%; a System folder hidden from
  the Browser. No covers, playlists, picture viewer or audiobook mode.
- AAC: not in the manual, but Headfonia (snippet), a Head-Fi owner
  (snippet) and a retailer (doctorhead.ru, opened) say it plays. Off
  until a device check.
- Card size: no maximum in the manual; Phile Web says 128 GB, a retailer
  256 GB, What Hi-Fi a 128 GB card.
- Covers: bliss says a file named `cover` works, with the image's own
  extension, as well as embedded art; it doesn't name `folder.jpg`. Owners
  disagree on folder art, so the definition writes covers inside the songs.
- Release: Japan, 2019-07-13 (Phile Web). The retailer marks it removed
  from sale: used-market only.
- Firmware 1.02 still rests on Head-Fi snippets only.

The definition: two drives (Built-in, Card) with no recognition hints and
no USB signature, so it's chosen by hand and the setup window asks which
drive is which; FAT32 only; music in `Music` (MP3, ALAC, FLAC, WAV, AIFF);
covers inside the songs at 500 px (owners advise under 800 px and
500 KB); `System` reserved; playlists ❓ (Cowon's own "partial" M3U,
songs in the playlist's folder), audiobooks, podcasts and photos ❌.

**Review (2026-12-14).** The maintainer turned AAC on: three sources
(a review and an owner, both snippets, and a retailer, opened) agree it
plays, so the music list is now MP3, AAC, ALAC, FLAC, WAV, AIFF. AAC and
covers each carry an app note saying they're untested.
