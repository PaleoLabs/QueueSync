# Zishan Z3 and Z4 (stock firmware): research notes

Checked 2026-12-05 for "Zishan Z3 / Z4 players" (#41). No one on the
project has either player, so every fact here is 🔶 until a device check.
Neither runs Android, and no source says Linux: both are microcontroller
players with Zishan's own firmware. Documentation is thin: one short Z3
manual, no Z4 manual found, and most facts come from Head-Fi posts seen
through search snippets (Head-Fi blocked direct fetching). No definition
yet: this note is the research only.

## Strongest sources

- Z3 user manual (English, short): https://www.manualslib.com/manual/1530307/Zishan-Z3.html
- Head-Fi Z3 thread: https://www.head-fi.org/threads/zishan-z3-hi-fi-player-thread.911846/
- Head-Fi Z4 thread: https://www.head-fi.org/threads/zishan-z4-dap-with-dual-dac-es9038q2m-dual-amp-opa1622-usb-32-bit-dsd-bluetooth-ldac-24-bit-balanced-2-5-4-4-lo-po-3-5mm.958858/
  (pages 4, 10, 24, 25, 38 and the showcase https://www.head-fi.org/showcase/zishan-z4.25337/)
- iXBT Z4 review (Russian): https://www.ixbt.com/live/comments/2965106
- Firmware: zishan.ru (refused the connection) and a Baidu Pan link in
  the Z3 manual (https://pan.baidu.com/s/1pLoSrzl; Head-Fi says the Z4's
  Baidu link no longer works).

## Variants that matter

- **Z3:** one body, several DAC boards: AK4490, AK4493, CS43198, and a
  later "Z3 9038" (ES9038) (Head-Fi Z3 thread). A later unit has a
  Muses02 op-amp. Op-amps are socketed. Same firmware family for all
  (firmware 0.4 "for all Z3 models", 4490/4493/43198; Head-Fi). The DAC
  doesn't change sync facts as far as known, except the card file
  system (below).
- **Z4:** one main version, dual ES9038Q2M, OPA1622 amps, QCC5125
  Bluetooth (LDAC/aptX HD), two USB-C ports (Head-Fi; iXBT).
- Related Zishan players (Z1, DSD, DSDs, T1, Z5) are not part of #41.

## Hardware

| | Z3 | Z4 |
|---|---|---|
| Chip / OS | STM32 microcontroller (UI, SD files, DAC), custom firmware; no Linux or Android found (Head-Fi, Z4 thread comparing Z1–Z3) | "standalone microprocessor with an RTOS" plus ATSAM3U1C for USB audio (Amanero-style) (Head-Fi Z4 p.4); iXBT names the ATSAM3UxC. No Linux or Android |
| Built-in memory | none for music (manual: music from TF card) | none for music (showcase lists only microSD) |
| Card | microSD, up to 256 GB, FAT32 (Z3 thread first post); manual says FAT32 or exFAT; one owner says exFAT only on the "Z3 9038" | microSD, up to 512 GB (showcase; one owner tested 512 GB); FAT32 or exFAT (Head-Fi firmware notes) |
| Limits | ≤ 10,000 audio files in total, ≤ 1,000 per folder, "or the system may crash" (manual) | not found |
| Latest stock firmware | 0.4 for all Z3 models; one owner mentions 0.5, unconfirmed. Dates not found | V0.3 (showcase, "newest"); a "0.4M" log seen in another Zishan thread may not be the Z4. Dates not found |
| M3U | no evidence of support | no ("doesn't even appear to have playlist functionality", Head-Fi review) |

Firmware install (both): copy `z3app.bin` / `z4app.bin` to the card's
root, power on, it installs (~40 s on the Z3), then delete the file, or
the Z4 checks it at every boot (manual; Head-Fi). Zishan told Head-Fi the
Z4 firmware is "hardware encrypted" and won't be opened.

## Connecting

- **Z3: card reader only, as far as found.** The manual's only USB
  feature is USB DAC mode (a setting), and it says to copy firmware with
  a card reader. No source mentions USB storage. Port: micro USB
  (Z3 thread).
- **Z4: USB storage on the "CHARGE" port** (iXBT: that port does charging
  and data; the second USB-C is USB DAC only). Head-Fi owners: connect
  through the charge port with Bluetooth and playback off, or copies
  fail; with no card in, nothing transfers. Speed about 4.5 MB/s
  (Head-Fi), "slow", so iXBT advises a card reader. Mass storage vs MTP
  is not stated; "transfer to the SD card" reads like mass storage.
- No mode prompt reported on connect. Drive name: not found (likely the
  card's own label, unconfirmed).
- **USB vendor:product ID: no source gives one** for either player.

## Music

- Z3 formats: **no list found.** Thread owners mention FLAC and DSD; the
  sister DSD Pro lists ALAC, AAC, APE, FLAC, DSD, MP3, WMA, WAV, but
  that is another model.
- Z4 formats (showcase list): ALAC (in .m4a, up to 24/48), APE, WAV,
  AIFF, plus FLAC, DSD (DSF confirmed; DFF not mentioned), MP3 and AAC-LC
  (not xHE-AAC) from owners. One owner: crashes "only on mp3" on the
  newest firmware. ISO + CUE plays.
- Browsing: a file browser only (down button from playback), with Play
  and Delete (Z3 manual; iXBT for the Z4). No artist/album library: Z4
  "doesn't scan" like other players (Head-Fi). So folder layout is the
  whole user interface.
- **Order: the order files were written to the card, not by name**
  (Z3 owner: tracks played 4-1-2-3; same on the Z1). Fix from the
  thread: copy files in name order. Z4 order not found. QueueSync should
  write each folder's files in track order.

## Covers

- Z3: nothing found.
- Z4: embedded art shows on the playback screen (iXBT: "all covers
  displayed correctly"). Must be in the file's tags; very large art works
  (an 8K JPEG) but loads slowly; owners advise ≤ 2000×2000, some albums
  failed until art was redone smaller (Head-Fi). `folder.jpg` support not
  mentioned.

## Playlists

- **No playlist support found on either.** Z4 review: no playlist
  function; a Zishan DSD review says the same of that model. Nothing on
  M3U/M3U8 for the Z3. Playlists off on stock.

## Audiobooks and podcasts

- No resume-position, bookmark or speed feature found for either. Play
  modes exist on the Z3 (manual doesn't list them). Off.

## Hidden files

- Nothing found. The file browser lists the card as it is, so `._*`
  files and `.queuesync` may show as entries and might count toward the
  Z3's 1,000-per-folder limit. Unknown.

## Third-party firmware

- **No Rockbox port** for the Z3 or Z4 found in search (rockbox.org's
  device list not opened). Zishan's T1 (Allwinner F1C100s) had a Zishan-made,
  "unstable" Rockbox build; not these players. Z4 firmware is encrypted
  (Zishan). Nothing meets the #72 bar.

## Open questions for a device check

1. Z3: does the micro USB port offer storage at all, or card reader only?
2. Z4: mass storage or MTP on the charge port; vendor:product ID; drive
   name on a Mac; any prompt on screen.
3. Play order inside a folder: write order confirmed? Z4 too?
4. Z3 formats: MP3, AAC, ALAC, WAV, AIFF each play or skip?
5. Do `._*` files show in the browser or break playback?
6. Z3 on exFAT and cards over 32 GB, per DAC board.
7. Any resume of position after power off (audiobooks)?
8. Latest firmware version and date for each.

## Not read

All Head-Fi pages directly (security check page); zishan.ru (connection
refused); manualzz copy of the Z3 manual (403); scribd copy; Baidu Pan
firmware; AliExpress listings (none found in search); Reddit (no hits).
