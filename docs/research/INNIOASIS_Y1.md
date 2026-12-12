# Innioasis Y1 (stock firmware): research notes

Checked 2026-12-02 for #30. No one on the project has a Y1, so every fact
here is 🔶 until a device check. The definition is minimal (decided by the
maintainer): music and audiobooks only; everything below marked "unknown" stays
off.

## Firmware

- Stock: Android 4.2 on a MediaTek MT6572 (SP Flash Tool scatter file
  `MT6572_Android_scatter.txt`), with Innioasis's own launcher. Versions
  seen: before 2.0.0 (needs "Device Type B" in Updater CE) to 3.1.2 (the
  base of the better-Y launcher mod). Updated with Innioasis Updater CE
  (innioasis.app), which keeps music and settings.
- **Rockbox is not upstream.** `rbutil.ini`, `tools/configure` and the
  Rockbox tree have no Innioasis target. The community "Rockbox for the
  Y1" (`multiwirth/rockbox-y1`, archived 2025-07) is Rockbox's Android
  app port, installed as the launcher on rooted stock. Its USB is
  Android's, not Rockbox's, so the "Rockbox.org" signature doesn't apply.
  Not defined.

## Connecting

- Innioasis's docs: connect by USB-C, press the center button to confirm
  "Turn on USB storage"; Finder shows a removable volume; press the
  center button again to turn it off. Some apps stop while it's on.
- A review: a USB drive, not MTP.
- **USB identity: unknown.** Android's USB storage on MediaTek usually
  reports vendor 0x0E8D, but nothing names the product ID or strings, and
  a MediaTek ID alone would match many devices. So no signature: the user
  chooses the Y1 in the setup window.
- **File system: unknown.** Android 4.2 reads FAT32; exFAT is allowed too
  so a working card isn't flagged.
- The microSD card is inside the case (no slot): no card-reader note.

## Music

- Innioasis's music app page: reads tags from MP3, M4A, FLAC, OGG, M4R
  and APE, not WMA, AAC, AMR or MMF. "AAC" is read as raw `.aac`;
  Apple's AAC is M4A. So MP3 and AAC are on, and FLAC (#129: QueueSync
  converts Apple Lossless songs to FLAC).
- Innioasis's spec and product pages (read 2026-12-07) list many more
  formats that play, WAV and AIF among them, but **not ALAC by name** (M4A
  is listed; it can hold either AAC or ALAC). WAV and AIFF stay off by
  the maintainer's decision (2026-12-07): they play, but the music app reads no
  tags from them, so they'd show as file names or "Unknown". With
  Convert on they become FLAC, with titles and covers. ALAC stays off
  until checked.
- Sorting: A–Z, Z–A, or creation time; titles by file name or tags. A
  review says albums sort by file name or title, not track number.
  QueueSync's "01 Title" file names sort correctly by file name.
- Library refresh after USB: unknown.

## Audiobooks and podcasts

- Y1 FAQ: books are recognised only in `Audiobooks`; elsewhere they play
  as music. Place is kept there, with bookmarks and speeds. Protected
  `.m4b`/`.aax` aren't read (plain `.m4b` unknown).
- Podcasts: no folder of their own; place kept only inside `Audiobooks`.
  Y1 FAQ (read again 2026-12-12): "The resume playback function only
  applies to audiobooks and podcasts stored in the 'Audiobooks' folder on
  the device." So podcasts sync there, one folder per show (#184,
  decided 2026-12-12). How episodes show in the Audiobooks app isn't
  documented; a forum user says they stay out of shuffle and keep
  bookmarks (anecdote only).

## Covers

- **Covers:** not documented by Innioasis: none of its docs pages, product
  pages or the Amazon listing (all read 2026-12-07) mentions album art,
  cover files or art inside songs. The better-Y launcher mod adds
  `cover.*` and `folder.*` support, so stock shows embedded art only, as
  the Y2's launcher does. So `albumCovers` has `style: embedded` (#111,
  docs/PLAYERS.md §5.1.1), at 480 px (the screen is 480 × 360). To check
  on a device (🔶).

## Unknown (off)

- **Playlists:** the music app has "Import M3U" and "Export M3U", but no
  folder, path style or encoding is given. A community script writes
  `.m3u` to `Playlists` with `/sdcard/Music/` paths, for the Rockbox app.
- **Photos:** Innioasis's Photo App page (read 2026-12-12): ".PNG and
  .JPG", folder and file windows, next/previous image, wallpaper wants
  pictures over 480 × 360. No fixed folder: QueueSync uses `Photos`
  (#185, decided 2026-12-12), at 960 × 720.

## Reserved

Android's folders (`Android`, `LOST.DIR`, `DCIM`, `Alarms`,
`Notifications`, `Ringtones`, `Download`, `Movies`, `Pictures`,
`Podcasts`), recordings (`Recording files` is the FM radio page's
default recordings folder), and community software's `.rockbox`,
`better-Y` and `Playlists`.

## Maker's documents (read 2026-12-07)

Innioasis has no Y1 manual PDF online. Its online docs
(https://www.innioasis.com/a/docs/docs-category/y1, 23 pages) were all
read, with the product page (https://www.innioasis.com/products/y1). A
printed manual exists (the macOS page mentions it), but the only copy
found, on manuals.plus, still refuses automated reads (403): **not read**.

The docs are one template shared with the Y2: apart from the menu, every
Y1 page is word for word the same as the Y2 page of the same name, many
say "Y2", and the shared spec page gives the Y2's battery, size and
weight. The "Transfer files to your player" page describes the **G1**
(MTP, OpenMTP), not the Y1. So a fact here counts as Innioasis's only
when it agrees with the Y1's own pages (the macOS, Windows and "content"
transfer pages, the music app page, the product page).

- **USB:** "Turn on USB storage" with the center button; USB storage
  mode, not MTP; a removable volume. Matches the connect steps.
- **Formats:** see Music. The product page lists MP3, WAV, FLAC, OGG,
  WMA, APE, M4A, AAC, MP2, AMR, MID, M4R, MMF, WV, AIF, AIFF, AU, RA, MKA,
  AC3, CAF; no ALAC. FLAC-first (#129) stands.
- **Covers:** nothing, either way. Embedded covers (#111) still rest on
  the better-Y mod alone.
- **Storage:** 64 or 128 GB built in, "no expandable microSD slot"
  (product page). Matches "card inside the case".
- **Playlists:** Import M3U and Export M3U ("as the name suggests"); the
  FAQ's "How to import M3U playlist?" has no answer. No folder, path
  style or encoding: still off.
- **Audiobooks:** only the `Audiobooks` folder; "encrypted audiobooks
  cannot be recognized, such as .m4b, aax". Matches.
- **Sorting:** A–Z, Z–A, creation time; titles by file name or song name.
  Matches.
- **Recordings:** FM radio recordings go to "Recording files" by default:
  now reserved.
- **Gaps:** USB identity, file system, library refresh, playlist folder
  and paths, covers. None is in any Innioasis document.

## Sources

- Innioasis docs: https://www.innioasis.com/a/docs/general-usage/content,
  `y1/faq`, `y1/music-app`, `y1/audiobook-app`, `y1/photo-app`,
  `y1/transfer-files-from-macos` (several say "Y2" in their text).
- Updater CE: https://innioasis.app/guide.html,
  https://innioasis.app/firmware-faq.html,
  https://innioasis.app/original-software-y1.html.
- Review: https://joelchrono.xyz/blog/innioasis-y1-review/.
- https://github.com/multiwirth/rockbox-y1,
  https://github.com/Leska1337/better-Y,
  https://github.com/someonethen2/innoasosy1playlistmaker.
- Innioasis Y1 docs and product page, read 2026-12-07: see Maker's
  documents.
- The manuals.plus manual refused automated reads (again 2026-12-07).

## Why the definition says what it does

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's. A minimal definition (#30): music and audiobooks only, from
Innioasis's docs. Playlists stay off until someone checks them on a Y1.
Podcasts (in `Audiobooks`, #184) and photos (in `Photos`, #185) were added
2026-12-12 from Innioasis's FAQ and Photo App page. Covers are on, embedded in the songs (#111):
the better-Y mod adding cover files is the evidence that stock reads only
embedded art. The community Rockbox for the Y1 is an
Android app, not a Rockbox build, and isn't defined.

Sources (checked 2026-12-02): Innioasis's Y1 docs
(www.innioasis.com/a/docs): Turn on USB storage, the music app's formats
and sorting, the Audiobooks folder (several of the Y1 pages say "Y2" in
their text). A Y1 review (joelchrono.xyz): USB drive, not MTP; tracks
sorted by file name or title, not track number. Nothing is checked on a
device yet: no one on the project has one.

- **`recognition.usbSignatures`** none: Android's USB storage, on a
  MediaTek chip. Its USB IDs and names aren't published, so it isn't
  recognised: the user chooses it in the setup window.
- **`recognition.cardReaderNote`** none: its microSD card is inside the
  case.
- **`storage.fileSystems`:** UNVERIFIED: no source names the file system.
  Android 4.2 reads FAT32; exFAT is listed so a card that works isn't
  warned about.
- **`storage.mountPath` `/sdcard`:** Android's card path (the Y1 playlist
  scripts use `/sdcard/Music/`). Not used: no playlists yet.
- **`baseFeatures.music`:** the music app reads tags from MP3 and M4A (and
  FLAC, OGG, APE), not raw `.aac`; Apple's AAC is M4A. MP3, AAC and FLAC
  are on (FLAC only ever comes from QueueSync's converter, #129). ALAC
  isn't named by Innioasis, so it stays off. WAV and AIFF play, but their
  tags aren't read, so they stay off (the maintainer, 2026-12-07) and are
  converted to FLAC when Convert is on.
- **`audiobooks`:** only books in `Audiobooks` keep your place; anything
  else plays as music. Protected `.m4b`/`.aax` aren't read.
- **Reserved root folders:** `Android`, `LOST.DIR`, `DCIM`, `Alarms`,
  `Notifications`, `Ringtones` are Android's own folders on the card;
  `Recording`, `Recordings` and `Recording files` (the FM radio page's
  default) hold the player's recordings and FM radio recordings; `.rockbox`, `better-Y`, `Playlists` are community
  software's: Rockbox for the Y1 and the better-Y launcher keep their files
  there, and the Y1 playlist scripts write to `Playlists`.
