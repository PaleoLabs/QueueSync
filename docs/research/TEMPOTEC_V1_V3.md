# TempoTec Variations V1 and V3 (stock firmware): research notes

Checked 2026-12-05. For "TempoTec V3, V3 Blaze and Variations V1 players" (#75). No one on the project has
one, so every fact here is 🔶 until a device check. All are HiBy OS
players (TempoTec's lightly changed copy) that use a microSD card. No
definition yet: this note is the research only.

**Four models hide behind two names:**

- **Variations V1** (2025, $89, dual CS43131): the current V1.
- **V1-A** (2019–2020, AK4377ECB): an older, different player. The
  firmware page has no entry for it; treat it as discontinued.
- **V3** (on sale by 2024-01, HiFi Guides; dual AK4493SEQ) and **V3 Blaze** (2025, the V3's
  successor). The firmware page lists them separately.

**Android, left out:** the Variations V6 runs Android 8.1 (firmware file
`TempoTec_V6Int_1.02G_…_8.1_user_update.zip`, firmware page; review
summaries call it Android 8.1). It would be an MTP player, not this note.

## Maker's pages re-read (2026-12-09)

No user manual for any of the three could be found or opened; that's a
stated gap, and only TempoTec's own pages below count as maker facts.

- **Variations V1 product page**
  (https://www.tempotec.net/products/tempotec-v1-hifi-music-player):
  "Audio Format Supported: wav, ape, flac, dsf, dff, iso, cue, wma, ogg,
  aac, opus, aiff, mqa, mp3". **No ALAC** (and no `m4a`), matching HiFi
  Oasis. TF card up to 2 TB; Wi-Fi, AirPlay, DLNA, HiByLink; dual
  CS43131. The page doesn't name the chip.
- **V3 Blaze product page**
  (https://www.tempotec.net/products/tempotec-v3-blaze): "X1600E … is
  adopted on V3 Blaze" (the R1's platform, now from the maker). Formats
  only as DSD512, PCM 32-bit/768 kHz, MQA: no codec list.
- **V1 firmware update instruction** (Google Drive PDF linked from the
  firmware page, V1.2, 2026-04-07): copy `v1.upt` and `v1_md5.txt` to
  the card root, then *Settings → System → Firmware update → Via
  SD-card*. Nothing on USB modes, playlists or covers.
- The plain **V3** has no product page on TempoTec's site any more (only
  V3 Blaze and V3-D are listed); its firmware stays at V1.0.

## Strongest sources

- TempoTec firmware page (V1, V3, V3 Blaze, V6; Google Drive links):
  https://www.tempotec.net/pages/firmware-download
- HiFi Oasis database: https://www.hifioasis.com/dap/tempotec-v3/ and
  https://www.hifioasis.com/dap/tempotec-variations-v1/ (both checked
  there 2026-11-30)
- HiFi Oasis Variations V1 review (2025-09-18, updated 2025-11-21):
  https://www.hifioasis.com/reviews/tempotec-variations-v1-review/
- audioreviews.org V3 Blaze review (2025-04-27): https://audioreviews.org/?p=87619
- HiFi Guides V3 thread (2024-01-21):
  https://forum.hifiguides.com/t/tempotec-variations-v3/41574
- iXBT V1-A review (2020-06-12): https://www.ixbt.com/live/comments/1001031
- Head-Fi V3 thread (55+ pages; blocked by a security check, so only
  search-result text was seen):
  https://www.head-fi.org/threads/tempotec-v3-dap-small-powerful-functional-with-hiby-os.971088/

## Popularity

#72's bar is written for firmware; applied loosely to players (reviews,
forum use, ongoing updates):

- **V3 / V3 Blaze: passes.** A Head-Fi thread of 55+ pages with posts
  into 2025, reviews (Headfonics, audioreviews, HiFi Oasis, HiFi
  Guides), a 2025 successor, and Blaze firmware built 2026-01-30.
- **Variations V1: passes, weaker.** A 2025 budget player with two
  firmware updates and several reviews and shop listings, but no big
  forum thread found.
- **V1-A: does not pass.** Old (2020 reviews), no firmware on TempoTec's
  page, two-card hardware (see table) that needs its own work.

## Hardware

| | Variations V1 | V3 | V3 Blaze | V1-A |
|---|---|---|---|---|
| Chip / OS | Ingenic X1600E (HiFi Oasis; the review says "unconfirmed but most likely"), HiBy OS | Ingenic X1000E (HiFi Oasis), HiBy OS | X1600E (audioreviews spec table), "Hiby 3 OS" | SoC not named; HiBy OS (iXBT) |
| Built-in memory | none for music (HiFi Oasis) | none (HiFi Oasis) | not stated | not stated |
| Card | one microSD, up to 2 TB (HiFi Oasis) | one microSD, up to 2 TB (HiFi Oasis) | one microSD, up to 2 TB (audioreviews) | **two** microSD, 256 GB each, exFAT (iXBT) |
| Track limit | 50,000 in the Music app (HiFi Oasis) | 50,000 (HiFi Oasis); a user says TempoTec told them 20,000 official (Head-Fi, search text) | unknown | unknown |
| Latest stock firmware | V1.2, no date; `v1.upt` dated Mar 26 on Drive (firmware page) | V1.0 on the page (`V3_Firmware_V1.0.rar`); a 2025-03 Head-Fi post names V3 1.3 (search text) | V1.2, file `TempoTec_V3_ANALOG_2025_1.2_202601301221.zip` (built 2026-01-30) | none listed |

Firmware notes (firmware page): V1 V1.2 added PEQ and Bluetooth track
info; V1.0 units can't update over the air, only from a `.upt` in the
card root. Blaze V1.2 fixed "incomplete random song scanning" and garbled
WAV text (the same fixes as HiBy R3 Pro II V1.4). V3 V1.0 added
"Read tracks under multi-layer files completely" (deep folders).

**Match with HiBy (see HIBY_R2_R3_II.md):** the V3 is on the R2 II / R3 II
(2023) platform (X1000E); the Variations V1 and V3 Blaze are on the R1 /
R3 II (2025) / R3 Pro II platform (X1600E). Same `.upt` card-root
update, same `playlist_data` folder, same `a:\` paths. A definition could
start from the matching HiBy one.

## Connecting

- USB-C "for charging and data transfer (USB 2.0)" (V1 review). V1-A works
  "as a card reader" over USB (iXBT). No source mentions MTP.
- Mode setting: TempoTec's V3 notes name *System → USB working mode →
  Device* and *System → USB device mode → Audio* for DAC use (firmware
  page). On HiBy's guides the other *USB device mode* choice is
  **Storage**; a Head-Fi user says to pick storage for file transfer
  (search text). Connect steps should say "USB device mode: Storage".
- **USB vendor:product ID: none found.** Probably HiBy's `0x32BB`, but
  unknown; product string unknown.
- Drive name: the card's volume label; nothing says otherwise.
- File system: exFAT up to 256 GB on V1-A (iXBT). Not stated for the
  others; the HiBy siblings take FAT32 and exFAT. Some V3 users lost
  folders on cards of 512 GB or more (HiFi Guides).

## Music

- Formats: V3 lists MP3, AAC, WAV, ALAC, AIFF (plus FLAC, APE, DSD, OGG,
  WMA) (HiFi Oasis). Variations V1 lists MP3, AAC, WAV, AIFF, but **not
  ALAC** (HiFi Oasis); unknown whether that is a gap or a missing line.
  V1-A lists all five (iXBT). Blaze: not listed.
- Library: manual *Music Settings → Update database* (V1 review). V1
  review says music must sit in a `Music` folder at the card root.
- Order: no source covers file-name vs tag order.
- Tags: reads Artist, **not Album Artist** (V1 review).

## Covers

- V1: keep art at 350 × 350 or smaller; some art didn't show, or stayed
  from the last track (V1 review).
- V3: most embedded art did not show, rescanning didn't help (HiFi
  Guides, 2024). Blaze can show the cover as a screensaver (audioreviews).
- External `cover.jpg` etc.: not mentioned for TempoTec; HiBy reads them.

## Playlists

- M3U: yes on V1 and V3 (HiFi Oasis).
- V1: `.m3u` in `playlist_data` at the card root; paths **relative**
  (`..\Music\…`) or HiBy-style `a:\Music\…`; use *Load playlist* if they
  don't show after a database update (V1 review). Same as HiBy R1.
- V3: saving a playlist on the player writes `playlist.m3u` into
  `playlist_data`; edited copies load with *Load playlist* (Head-Fi,
  search text). Playlists made on the player can't be deleted, and songs
  can't be reordered (HiFi Guides; Head-Fi search text).
- Unknown: `.m3u8`, forward slashes, LF vs CRLF, encoding.
- Verdict: playlists **on** for V1 and Blaze (X1600E, R1 format);
  **likely** for V3, check like the X1000E HiBy models.

## Audiobooks and podcasts

- Nothing found: no audiobook mode, resume or `.m4b`. Blaze reads
  e-books (audioreviews). Both **off**.

## Hidden files

- Nothing found on `._*`, `.DS_Store` or hidden folders.

## Third-party firmware

- None found (searched Rockbox, GitHub). The HiBy R1's Sonix does not
  list TempoTec players.

## Open questions for a device check

1. USB vendor:product ID and product string in Storage mode (`32bb:…`?).
2. Is the Storage choice under *USB device mode* on every model, and the
   default?
3. Variations V1: does ALAC in `.m4a` play?
4. V3 (X1000E): do `.m3u` files in `playlist_data` load, with relative
   paths? Automatic or only via *Load playlist*?
5. Must music be under `Music/`, or is the whole card scanned?
6. Track order in a folder; covers: `cover.jpg` read, size limit.
7. Do `._` files show as songs?
8. File systems on cards over 512 GB (lost folders report).

## Not read

The Head-Fi V3 and V1/V1A threads and showcases (security check; only
search-result text used); TempoTec product pages (HTTP 429); Headfonics
V3, Blaze and V1 reviews and Audiophile Heaven (403); the V1 update
instruction PDF (Google sign-in); any user manual.
