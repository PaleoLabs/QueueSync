# Sony NW-E393 / E394 / E395 Walkman (stock firmware): research notes

Checked 2026-12-05, re-checked 2026-12-11 (see the end). For "Sony NW-E39x Walkman player" (#78). No one on the project has
one, so every fact here is 🔶 until a device check. A small screen player
(not Android) with built-in memory only. Defined 2026-12-11 (see "Re-check" at the end).

## Strongest sources

- Sony Help Guide, NW-E393/E394/E395 (English):
  https://helpguide.sony.net/dmp/nwe390/v1/en/index.html
  (the "L" bundles, NW-E393L/E394L, have their own copy at `.../nwe390l/...`)
- Sony Help Guide, NW-WS413/WS414: https://helpguide.sony.net/dmp/nwws410/v1/en/index.html
- Sony Japan firmware page (1.01):
  https://www.sony.jp/products/overseas/contents/support/info/info_nw-e394_firmware_20161021.html
- Wikipedia, Walkman E Series: https://en.wikipedia.org/wiki/Walkman_E_Series
- Sony Community, "Create Walkman playlist on Linux" (NWZ-E384, M3U; 403,
  read via search summary): https://community.sony.de/t5/portable-audio/create-walkman-playlist-on-linux/td-p/2312408

## Popularity

- Released February 2016 as the follow-on to the NWZ-E380 (2013)
  (Wikipedia). Sold through mainstream shops: Best Buy (122 reviews,
  4.3/5), B&H, Walmart, Adorama, Coolblue, Galaxus (search results).
- **No longer sold new in most places.** CDW lists it discontinued
  (black 2025-06-03, red 2026-03-23); Sony NZ's page is archived; Adorama,
  Coolblue, LDLC say gone. Some shops show "out of stock" only.
- Installed base: no sales figures found. Ten years of mass-market retail
  suggests many units still in use, but that is an inference.

## Hardware

| | NW-E393 | NW-E394 | NW-E395 |
|---|---|---|---|
| OS | Sony's own (not Android); nothing more stated | same | same |
| Built-in memory | 4 GB | 8 GB | 16 GB |
| Card | none (no slot in specs) | none | none |
| Screen | 1.77" 128 × 160 TFT | same | same |
| USB | Hi-Speed USB 2.0, micro USB | same | same |
| Latest firmware | 1.01, 2016-10-21 (shuffle fix, "other" fixes); Mac .dmg for macOS 10.8–10.12; can't roll back (Sony JP) | same file `NW-E390_V1_01` | same |

Sources: Help Guide specifications and "Maximum recordable number of
songs"; Sony JP firmware page. The player may also have updated itself
to 1.01 (Sony JP: "automatic update function").

**NW-WS413/WS414** (sport, no screen): same Finder steps, same `MUSIC`
rule, same format table, Folder/Playlist/Album play modes (WS410 Guide).
Treat it as the same family; not checked further.
**"NWZ-E39x"**: not a separate series. Some shops list the E394 as
`NWZE394B` (Sony NZ, Appliances Online). The older **NWZ-E380** (2013)
is a different, earlier generation; only one M3U report found (below).

## Connecting

- **USB mass storage, not MTP**, as far as the Guide shows: Mac users drag
  files in Finder to a drive named **WALKMAN** in the sidebar (E390 and
  WS410 Guides, "Transferring content using the Finder"). No mode menu;
  the player can't be used while connected.
- One drive only (no card). Defined as `sony.walkman-e390`.
- **USB vendor:product ID: not found.** Vendor should be Sony `054c`, but
  no source gives the product ID. Chosen by hand until checked.
- **File system: not stated.** Sony says never format it from a computer;
  if you did, format again on the player ("Formatting memory").
- Sony's Mac app: Content Transfer (drags music and iTunes playlists).
  The first connection can take minutes to be recognized (Guide, Q&A).

## Music

- Formats (Guide "Supported formats"): **MP3** (32–320 kbps, 32/44.1/48 kHz),
  WMA (no DRM), **WAV** (44.1 kHz/16-bit only), **AAC** (.mp4/.m4a/.3gp,
  16–320 kbps, up to 48 kHz; no DRM). **No FLAC, ALAC or AIFF listed.**
  QueueSync's safe set: MP3, AAC, WAV (44.1 kHz).
- **Folders:** music goes in `MUSIC`; files elsewhere "may not" play.
  Don't rename root folders (`MUSIC`, `PICTURE`, `DCIM`). Plays content
  in the 1st to 8th folder level ("Notes for transferring content").
- **Track/file limit: not stated.** Only "the maximum number of
  transferable files" is mentioned, with no number (Q&A). The songs table
  is capacity only (E395: ~3,700 MP3 at 128 kbps).
- **Order:** Sony says drag-and-drop tracks may not play in album order
  and may not show in transfer order; its fix is a playlist made on the
  computer (Q&A, "Songs are not played back in the expected order"). So:
  **order inside an album, file name vs tag, unknown.**
- Duplicates show if two programs transferred the same content (Q&A).

## Covers

- Cover art "may not" show for songs copied with Finder; Sony says
  register art in Music Center or iTunes instead (Q&A, "Thumbnails ...
  not displayed"). Whether that means embedded art (likely what iTunes
  writes) or something else is **not stated**. No size limits given;
  photo JPEG limit is 2048 × 2048 baseline.
- `folder.jpg` / `cover.jpg`: no source.

## Playlists

- Home menu has **Playlists**: plays "playlists transferred ... such as
  with Music Center for PC" (Guide). Content Transfer moves iTunes
  playlists (Guide). **The file format is not named in the E390 Guide.**
- M3U: an NWZ-E384 (older E380) owner got an `.m3u` working by putting it
  in `MUSIC/` with paths relative to `MUSIC/` (Sony Community, via search
  summary). No report found for an E39x itself.
- Playlist cover art isn't shown (Guide).
- So: **playlists likely, unconfirmed**; off until a device check.

## Audiobooks and podcasts

- No `PODCASTS` or `AUDIOBOOKS` folder in the E390 Guide; Finder steps
  name only `MUSIC`, `PICTURE`, `DCIM`. (Older Walkmans had `PODCASTS`;
  not these.) No speed control, bookmarks or per-file resume found.
- So: off, or as music.

## Hidden files

- Nothing from Sony on `._*`, `.DS_Store` or hidden folders.

## Open questions for a device check

1. USB vendor:product ID; FAT32 or exFAT after an on-device format?
2. Does an `.m3u` (or `.m3u8`) in `MUSIC/` with relative paths show under
   Playlists? Encoding, `#EXTM3U`, Mac-style names?
3. Track order inside an album folder: file name or tag track number?
4. Embedded cover art from Finder copies; size limit; `folder.jpg`?
5. Do `._*` files show as tracks or as "cannot play"?
6. Track count limit; behaviour past it.
7. Does the WS413 match (no screen: Playlist Mode as the M3U test)?

## Not read

Sony regional support and community pages (HTTP 403; some facts above
are from search summaries); the full `print.html` Help Guide; the
LinuxQuestions NWZE394B thread (403; its lsusb lists showed no player);
USB ID lists (linux-usb.org certificate error); the NWZ-E380 Guide.

## Re-check, 2026-12-11 (before the definition, #78)

A verifier read every page of the E390 (184), E390L (168) and WS410 (153)
Help Guides and Sony Japan's firmware page; I spot-checked the key pages.
Changes to the notes above:

- **Connection:** the guides never say "mass storage" or "MTP"; they name
  the Finder drive `WALKMAN` and say the Walkman can't be used while
  connected ("Connected USB. The player cannot be operated."). The
  **E390L** guide adds: if Music Center doesn't recognize the Walkman,
  "switch the file transfer mode" (steps on musiccenter.sony.net, not
  readable here). So the L models may have an MTP/mass-storage switch;
  "no mode menu" above is unsupported. No Mac eject steps in any guide.
- **First connection:** "it may take a few minutes to be recognized";
  check after about 10 minutes. A long-unused Walkman may need about
  10 minutes of charging first.
- **Order:** the Folder list shows folders, then files, "in name order",
  case-insensitive. Order under Album is still not stated.
- **Database:** after a big transfer it takes "more than 1 minute" before
  the Walkman can be used after unplugging. No manual rebuild.
- **Format:** Settings › Common Settings › Reset/Format › Format › Yes;
  erases the factory sample data and the software installer too. Reserved:
  `MUSIC`, `PICTURE`, `DCIM`; an `Important_Information` file sits in the
  memory.
- **Formats:** AAC 8–48 kHz, MP3 32–48 kHz, WAV 44.1 kHz 16-bit only, WMA
  44.1 kHz; no FLAC, ALAC or AIFF.
- **Photos:** JPEG up to 2048 × 2048 from `PICTURE`/`DCIM`; no video.
- **Firmware:** the Sony JP page names only the NW-E394; "can't roll back"
  isn't on it, and the E393/E395 sharing the file is an inference.
- **Retailer and discontinued claims** weren't re-checked (sites refused).
- **WS413/WS414:** same Finder steps, 8-level rule and format table, but
  no screen, a cradle, no photos, no cover or order Q&As: left out of the
  definition.

**Definition (`sony.walkman-e390`):** one drive (`disk` role, word
"Walkman", volume name `WALKMAN`); MP3, AAC, WAV in `MUSIC`, limited to
44.1 kHz and 16-bit (so no WAV is sent that it can't play; 48 kHz lossy
songs are converted too); covers inside the songs, 500 px; `PICTURE`,
`DCIM`, `Important_Information` reserved; photos in `PICTURE` at
320 × 256 (#185, 2026-12-12: Sony's "Transferring content using the
Finder" says photo "files or folders" go in `PICTURE` or `DCIM`; viewing
is landscape; the spec page says JPEG Baseline, `.jpg`, up to
2,048 × 2,048; QQVGA 128 × 160 screen); playlists, audiobooks and podcasts
off; FAT32 and exFAT accepted; no USB signature. Device checks:
DEVICE_CHECKS §30.
