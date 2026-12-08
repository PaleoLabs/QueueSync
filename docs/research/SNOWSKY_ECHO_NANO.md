# Snowsky Echo Nano (stock firmware): research notes

Checked 2026-12-05. For "Snowsky Echo Nano player" (#79). No one on the project has
one, so every fact is 🔶. Only what differs from the Echo Mini, Echo and
Disc is here; everything else, see [SNOWSKY.md](SNOWSKY.md). The
built-in definition (`snowsky.echo-nano`) is made from this note.

## Strongest sources

- FiiO forum changelog (V1.2.0 to V3.0.0):
  https://forum.fiio.com/note/showNoteContent.do?id=202605161533005115232
- FiiO parameters page: https://fiio.com/ECHONANO_parameters
- FiiO FAQ and quick start: https://fiio.com/newsinfo/1132454.html
- FiiO news index (firmware posts): https://www.fiio.com/fiionews
- HiFi Oasis: review (2026-07-06, updated 2026-07-17) and database page
  (firmware checked 2026-11-30).
- Notebookcheck (leak 2025-11-28; US launch 2026-07-27), IBTimes
  hands-on (2026-08-03), The Gadgeteer (2026-08-04).

## Popularity

- 🔶 Wide press at launch (Notebookcheck, What Hi-Fi, TechRadar, Gear
  Patrol, StereoNET, IBTimes, Headfonics, HiFi Oasis). $49.99 on Amazon
  US (Notebookcheck); kakaku.com lists a Japan release of 2026-08-07.
- 🔶 No sales or rating counts found. FiiO ships its firmware alongside
  the Echo Mini's and Echo's (news index). Mainstream budget player, not
  niche.

## Hardware

| | Echo Nano |
|---|---|
| Chip | 🔶 Rockchip RK NanoD (FiiO parameters page; HiFi Oasis agrees) |
| Built-in memory | 🔶 conflicting: FiiO puts firmware and "Format disk" on internal memory, size not stated; Amazon 512 MB (per IBTimes); Headfonics 240 MB (search snippet only); HiFi Oasis "none" |
| Card | 🔶 one microSD up to 256 GB, "limited by the main chipset"; NTFS not supported (FiiO FAQ); exFAT/FAT32 (PB Tech listing) |
| Latest stock firmware | 🔶 V3.0.0 (2026-12-04, forum changelog) |
| Track limit | 🔶 8,192 (HiFi Oasis; not in FiiO's pages) |
| M3U added | 🔶 V2.0.0 (2026-10-30, "Added M3U playlist functionality") |

🔶 The changelog starts at V1.2.0 (2026-05-16), so it shipped before the
July US launch.

## Same family as the Echo Mini?

No, as far as sources show. 🔶 Its chip is the RKNanoD, as in the
**Echo**, not the Echo Mini's RKnano (SNOWSKY.md table). 🔶 Its firmware
is its own line: own version numbers, image `xxx.img` vs the Echo Mini's
`HIFIECxxx.img` and the Echo's `ECHOVxxx.img` (FiiO news 1144405).
🔶 Its releases track the Echo's: M3U in Echo V2.0.0 and Nano V2.0.0 the
same day (2026-10-30); Echo V3.0.0 and Nano V3.0.0 both 2026-12-04 with
file-name sorting. Treat it as an Echo sibling; no source says the code
is shared. No EchoPod or other third-party firmware for it was found.

## Differences from the Echo Mini

- 🔶 **USB:** three modes: local playback, USB DAC, USB data (parameters
  page). FAQ: once connected, Previous/Next switches to USB DAC mode.
  Whether it asks on connect, as Echo Mini V2.4.0 does, is not stated.
  USB identity: unknown. USB 2.0.
- 🔶 **Drive name:** not found. FAQ: after formatting, "the computer
  name" reverts to default and a restart restores it, so the firmware
  sets a volume name. One drive or two on a Mac: not stated.
- 🔶 **Formats:** DSD, WAV, FLAC, APE, MP3, OGG, M4A, WMA, plus CUE
  (FAQ). FAQ says **AIFF is not supported**; ALAC not mentioned. No
  gapless (HiFi Oasis). Lyrics from a same-named `.lrc`, UTF-8 or ANSI.
- 🔶 **Playlists:** M3U since V2.0.0; how to write them is undocumented,
  as for the others. HiFi Oasis's July review says no M3U (pre-V2.0.0).
- 🔶 **Covers:** not mentioned anywhere. 0.91-inch OLED; the leak called
  it monochrome. FiiO's page also once calls it an LCD.
- 🔶 **Order:** FAQ: file browser by copy time; albums by track number
  (V1.2.0: CD number, then track, then file name); other categories by
  file name. V3.0.0: browser by file name, folders first, numbers by
  value. HiFi Oasis: plays files in name order.
- 🔶 **Tags:** V1.5.0 and V1.7.0 fixed ID3 display (APE, WMA). Garbled
  titles: change language and refresh the media library (FAQ).
- 🔶 **Other:** no Bluetooth; Favorites can live on the card (V1.3.0
  fix); remove the card before a firmware update (FiiO news).

## Maker's documents (read 2026-12-07)

FiiO publishes a **quick start guide and an FAQ page, no full manual**,
for the Echo Nano. FiiO's support page (https://www.fiio.com/supports)
links only the FAQ (https://www.fiio.com/ECHONANO_FAQ, the same text as
https://fiio.com/newsinfo/1132454.html).

- **Quick start guide**, linked from the FAQ:
  https://fiio-instruction.fiio.net/%E5%BF%AB%E9%80%9F%E5%85%A5%E9%97%A8/2026/ECHO%20NANO.pdf
  (6 pages, **Simplified Chinese only**, pictures of text: read from
  rendered pages, not extracted). It covers the buttons (power, volume
  knob, play/pause, previous/next, microSD slot, USB-C for charging and
  data), the menus (File browse, Media library, Music play, Music
  settings: loop mode, volume limit, EQ, filter; System settings:
  language, screen timeout, screen flip), deleting a song from the file
  browser, and safety. Its only pointer for details is
  http://www.fiio.com/supports .
  **Nothing on formats, covers, playlists, USB modes or the library.**
  The menu list has no photo, audiobook or podcast section, which agrees
  with the definition.
- **FAQ** (re-read 2026-12-07): agrees with everything this note already
  takes from it (formats with **AIFF not supported** and ALAC not named,
  256 GB card limit, no NTFS, sort order, `.lrc` lyrics, firmware `.IMG`
  in the internal storage's root). It adds a System settings › Music
  Support screen listing the formats, and Format disk (internal memory)
  and Format TF card. Nothing on covers or M3U.
- So covers and playlists stay undocumented by FiiO: the definition
  marks both as guesses and syncs neither.

## Open questions for a device check

- USB vendor/product ID; drive name(s); one drive or two on a Mac.
- Real internal memory size, and whether it is usable for music.
- Is there a connect prompt for data vs DAC mode?
- M3U: folder, path style, `.m3u` vs `.m3u8`, encoding, order kept?
- Cover art: shown at all on the OLED?
- Library refresh: automatic or by hand; `._` files and hidden folders.
- ALAC in `.m4a`, AAC playback; track limit on V3.0.0.

## Not read

- Headfonics review (403) and manuals.plus listing (403).
- A full manual: none published (FiiO's support page links only the FAQ).
- Amazon listing; What Hi-Fi, TechRadar, StereoNET
  articles (search snippets only).
- Head-Fi and Reddit: no Echo Nano thread found in searches.
