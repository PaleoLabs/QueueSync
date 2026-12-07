# Innioasis Y1 (stock firmware): research notes

Checked 2026-12-02 for #30. No one on the project has a Y1, so every fact
here is 🔶 until a device check. The definition is minimal (decided with
Brian): music and audiobooks only; everything below marked "unknown" stays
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
  converts Apple Lossless songs to FLAC). ALAC (also M4A), WAV and AIFF
  aren't mentioned: off until checked.
- Sorting: A–Z, Z–A, or creation time; titles by file name or tags. A
  review says albums sort by file name or title, not track number.
  QueueSync's "01 Title" file names sort correctly by file name.
- Library refresh after USB: unknown.

## Audiobooks and podcasts

- Y1 FAQ: books are recognised only in `Audiobooks`; elsewhere they play
  as music. Place is kept there, with bookmarks and speeds. Protected
  `.m4b`/`.aax` aren't read (plain `.m4b` unknown).
- Podcasts: no folder of their own; place kept only inside `Audiobooks`.
  Off, with a reason in the app.

## Covers

- **Covers:** not documented by Innioasis. The better-Y launcher mod adds
  `cover.*` and `folder.*` support, so stock shows embedded art only, as
  the Y2's launcher does. So `albumCovers` has `style: embedded` (#111,
  docs/PLAYERS.md §5.1.1), at 480 px (the screen is 480 × 360). To check
  on a device (🔶).

## Unknown (off)

- **Playlists:** the music app has "Import M3U" and "Export M3U", but no
  folder, path style or encoding is given. A community script writes
  `.m3u` to `Playlists` with `/sdcard/Music/` paths, for the Rockbox app.
- **Photos:** a photo app (PNG, JPG); folder unknown.

## Reserved

Android's folders (`Android`, `LOST.DIR`, `DCIM`, `Alarms`,
`Notifications`, `Ringtones`, `Download`, `Movies`, `Pictures`,
`Podcasts`), recordings, and community software's `.rockbox`, `better-Y`
and `Playlists`.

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
- The manuals.plus manual refused automated reads.

## Why the definition says what it does

Moved here from the Swift definition when the built-in players became a JSON catalog (#55); JSON can't hold comments. Field names are the JSON's. A minimal definition (#30): music and audiobooks only, from
Innioasis's docs. Playlists, podcasts and photos stay off until
someone checks them on a Y1. Covers are on, embedded in the songs (#111):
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
  (also M4A), WAV and AIFF aren't mentioned, so they stay off.
- **`audiobooks`:** only books in `Audiobooks` keep your place; anything
  else plays as music. Protected `.m4b`/`.aax` aren't read.
- **Reserved root folders:** `Android`, `LOST.DIR`, `DCIM`, `Alarms`,
  `Notifications`, `Ringtones` are Android's own folders on the card;
  `Recording`, `Recordings` hold the player's recordings and FM radio
  recordings; `.rockbox`, `better-Y`, `Playlists` are community
  software's: Rockbox for the Y1 and the better-Y launcher keep their files
  there, and the Y1 playlist scripts write to `Playlists`.
