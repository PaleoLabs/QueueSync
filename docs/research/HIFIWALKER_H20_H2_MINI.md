# HiFi Walker H20 Ultra and H2 Mini: research for its player definition

Researched 2026-12-05. For "HiFi Walker H2 / Surfans F20: stock firmware"
(#54): these are two newer HiFi Walker players that share the H2 name but
not its hardware (see [HIFIWALKER_H2_SURFANS_F20.md](HIFIWALKER_H2_SURFANS_F20.md)).
No one on the project has either, so every fact here waits on a device
check. Each fact is labelled:

- **HiFi Walker** — hifiwalker.com product pages, blog posts, Download
  Center, or the user manual as quoted by search results. **Caution:** the
  blog posts are many, marketing-style, and often contradict each other
  (battery life, DSD limits, Bluetooth version). Treat them as weak.
- **Users** — reviews and forums. **None found** for either model.
- **Unknown** — nothing found; on the device checklist.

Source access: hifiwalker.com product pages answered HTTP 429 every time;
every manuals.plus page (both manuals) answered 403, and the H2 Mini
manual PDF downloaded but had no text layer. Manual facts below come from
search-result snippets only.

## The player in one paragraph

| | H20 Ultra | H2 Mini |
|---|---|---|
| OS | **HiFi Walker:** "Linux player", not Android; local files only. One blog post contradicts this (says it has "Android OS" for the official app); the FAQ says not Android | **HiFi Walker:** grouped with the "Linux players"; no Android, local files only |
| Chip (SoC) | **Unknown** | **Unknown** |
| DAC / amp | ESS ES9038Q2M, dual RT6862/RT6863 amps, FPGA for native DSD (**HiFi Walker**) | ESS ES9218PC (**HiFi Walker**) |
| Screen / controls | 4-inch touchscreen, ALPS volume knob, physical play buttons | 1.54-inch IPS touchscreen, ALPS key plus up/down keys (one page says "button-driven menu") |
| Internal storage | none stated | none stated |
| Card | one microSD, up to 512 GB (HiFi Walker product/blog); the manual on manuals.plus says up to 1 TB. 128 GB card in the box | one microSD, up to 512 GB; 64 GB card in the box |
| Outputs | 4.4 mm balanced, 3.5 mm; one page adds coaxial | 3.5 mm only |
| Battery | 3000 mAh | 500 mAh; 42 g |
| Price | $239.99 sale / $299.99 list | $109.99 sale / $137.49 list |
| Release year | **Unknown** (blog posts from 2026 call it "new"; Amazon listings B0DFQC7M8P and B0FJ1NF7WF) | **Unknown** (marked "NEW" on the site; Amazon B0DCF9M418) |
| In production? | **Yes**, sold on hifiwalker.com in December 2026 | **Yes**, same |
| Popularity | **Low evidence.** No independent review, Head-Fi thread or Reddit thread found; only HiFi Walker's own blog | Same |

**Hint, not a fact:** the H20 Ultra's Wi-Fi is "exclusively" for
**HiByLink** (HiFi Walker FAQ), and one H2 Mini post lists HiBy's **UAT**
Bluetooth codec. Both are HiBy technologies, so these players may run a
HiBy-licensed Linux system (like the HiBy R1, see [HIBY_R1.md](HIBY_R1.md)),
not the Ingenic X1000 / Eros Q firmware of the original H2. No source says
so. If true, the HiBy R1 note's facts (playlist folder, USB IDs) become the
best guide.

## How they differ from the H2 / Surfans F20

- Different DACs (ES9038Q2M, ES9218PC vs the H2's ES9018K2M), touchscreens
  (the H2 has none), Bluetooth 5.1 with LDAC (H2: older Bluetooth).
- Same: microSD-only storage, USB mass storage, **14,999-song library
  limit** (HiFi Walker gives it for the whole line, H2 included).
- **Not Rockbox players.** Rockbox Utility lists the H2 (Eros Q family),
  not the H20 Ultra or H2 Mini (ROCKBOX_EROSQ.md); nothing found on custom
  firmware for either.
- Menus differ: H2 *Settings › Music Scan*; H2 Mini *System Settings ›
  Scan Mode*; H20 Ultra USB Mode has three choices (below). So the H2's
  stock-firmware facts must **not** be copied over.

## Answers

### Connecting to a Mac
- **HiFi Walker:** both are USB mass storage ("USB2.0 MSC", USB 1.1
  compatible for the Ultra); on a Mac they show in Finder under
  Locations. No MTP mentioned.
- **H20 Ultra (manual, via search):** *System Settings › USB Mode*: Charge
  Only, **Data** (file transfer), or DAC.
- **H2 Mini:** USB Mode offers "USB version choices" (HiFi Walker blog,
  which warns these don't match the H2's). It also works as a USB DAC to a
  phone or computer. **The exact mode names are Unknown.**
- **USB vendor/product IDs, manufacturer/product/serial strings, SCSI disk
  strings: Unknown** for both. Nothing in usb.ids, devicehunt or posted
  lsusb dumps.
- **Drives:** one (the card). Whether the computer sees anything without a
  card is **Unknown** (the H2 shows nothing).
- **File system:** blog posts advise exFAT above 32 GB (both models); one
  H2 Mini post says FAT32. Whether firmware updates need FAT32 (as on the
  H2) is **Unknown**. NTFS, partition layout, volume name: **Unknown**.

### Folder layout
- **Unknown** for both: no required folders, database files or hidden
  folders found. Blog advice only: Artist › Album › Tracks, at most four
  levels, ASCII names (H2 Mini).

### Music
- **H20 Ultra (HiFi Walker spec table):** DSD256, AIFF, APE, WAV (to 768
  kHz), OGG, DFF, AAC, FLAC, WMA, MP3; PCM to 32-bit/768 kHz; native DSD
  (no DoP). The manual also names ALAC. So all of Apple's formats (MP3,
  AAC, ALAC, AIFF, WAV) are listed.
- **H2 Mini:** lists vary by post. The fullest: DSD256/128/64, FLAC, WAV,
  AIFF, APE, ALAC, WMA Lossless, MP3, AAC, OGG. Another says DSD only to
  DSD128 by DoP and that 32-bit files are downsampled to 24-bit.
- **Gapless:** H2 Mini *Settings › Audio › Gapless* (one blog post).
  H20 Ultra **Unknown**.
- **Library:** both scan into a library (14,999 songs max). H2 Mini: *System
  Settings › Scan Mode*, Automatic (scans when the card goes in or USB is
  unplugged) or Manual ("Song Scan"). H20 Ultra views: All Music, Recently
  Played, Recently Added, Albums, Artists, Genres (manual snippets).
- **Tags read (album artist, disc, compilation, sort): Unknown.** Name or
  path length limits, unshown characters: **Unknown**.

### Playlists
- **H20 Ultra:** makes its own playlists on the player (a song's "…" menu ›
  add to playlist); the manual caps custom playlists at **eight**. Whether
  it imports `.m3u`/`.m3u8` is **Unknown** (only blog advice to "use M3U
  playlists", no mechanism).
- **H2 Mini:** a playlists view exists; import of `.m3u` is **Unknown**.
- Folder, path style, BOM, line endings: **Unknown**. Don't assume the
  H2's "root of the card, open from Explorer" rule.

### Album art
- **H20 Ultra:** shows album covers (manual). Embedded vs folder file,
  size limits: **Unknown** (the H20 Pro FAQ says embedded art).
- **H2 Mini:** the screen shows album art (HiFi Walker blog). Source of
  art, limits: **Unknown**.

### Audiobooks / Podcasts
- **Unknown** for both. No audiobook mode, `.m4b` or resume-per-book found.

### Video / Photos
- **Unknown.** No source mentions video or photos for either; probably
  none (audio-only marketing).

### Other
- **Lyrics:** H20 Ultra shows synced lyrics (manual). The H20 Pro FAQ:
  `.lrc` with the same name in the same folder; likely the same, **not
  confirmed** for the Ultra. H2 Mini **Unknown**.
- **E-books:** none for either (the H2 Touch has them, per one post).
- **Play counts/ratings written back: Unknown.** The Ultra has a Recently
  Played list, so it stores something; where is **Unknown**.
- **Bluetooth:** 5.1, LDAC, aptX HD, two-way (send and receive), both
  models. **Wi-Fi:** H20 Ultra, HiByLink and firmware updates only. H2
  Mini: none stated.

### Firmware
- **H20 Ultra:** update over Wi-Fi from *System Settings › Firmware
  Update* (manual); read the version at *System › About › Software
  Version* (Download Center).
- **H2 Mini:** version at *System Settings › About This Device*
  (Download Center). Update method **Unknown** (blog says download from
  the website).
- The Download Center needs the version typed in; it lists no files. Its
  page text says "V2.3" is latest, but in every model's section, so it
  isn't clear that applies to these two.
- Custom firmware: none found for either.

## What this means for QueueSync

- **Not one definition with the H2 / F20.** Different firmware, menus and
  perhaps a different OS family. Two separate players (or a pair, if a
  device check shows they share firmware).
- **Content kinds:** music on. Playlists **off until a device check**
  shows `.m3u` import. Video, photos, books, podcasts off. Audiobooks off.
- **Formats:** Apple's formats look covered on the H20 Ultra (AIFF and
  ALAC named); H2 Mini mostly too, from weaker sources.
- **Art:** embed art in files is the safe default; size limit unknown.
- **Library limit:** warn above 14,999 songs (both).
- **Recognition:** no USB IDs yet. If they turn out to be HiBy-based, check
  for HiBy's vendor `0x32BB` (as on the R1). Lyrics (`.lrc`) a likely
  future extra on the Ultra.
- **Weak demand evidence:** no independent reviews or forum threads. Low
  priority next to the H2 and F20.

## Device checklist

1. USB vendor/product IDs, manufacturer/product/serial and SCSI strings in
   Data mode (Ultra) and the H2 Mini's file-transfer mode; is it HiBy's
   `0x32BB`?
2. The SoC and OS: HiBy OS or other? (System › About, any HiBy branding.)
3. Volume name, file system (exFAT vs FAT32 for updates), partition table.
4. Does the drive appear with no card in?
5. `.m3u`/`.m3u8` import: which folder, path style, slashes, BOM, line
   endings, `#EXTINF`; and where the eight on-device playlists are saved.
6. Album art: embedded only, or `folder.jpg`/`cover.jpg`? Size limit,
   progressive JPEG?
7. Tags: album artist, disc number, compilation, sort tags; track order in
   albums.
8. AAC and ALAC `.m4a` from Apple Music actually play; AIFF on the H2 Mini.
9. Gapless on the Ultra; audiobook resume on either.
10. Hidden files: do `._*` / `.DS_Store` show or break the scan? Any
    database folder on the card to leave alone?
11. Lyrics: `.lrc` and embedded on each model.
12. Firmware version on a new unit; release year of each model.

## Sources

https://hifiwalker.com/products/h20-ultra (429; facts from search snippets)
https://hifiwalker.com/products/hifi-walker-h2-mini (429; facts from search snippets)
https://hifiwalker.com/pages/download
https://hifiwalker.com/blogs/dap-guides-tips/hifi-walker-h2-to-h20-ultra-hi-res-portable-audio-players-2026
https://hifiwalker.com/blogs/dap-guides-tips/h20-ultra-hi-res-dap-review-zinc-alloy-build-dsd-decoding-usb-dac-mode-for-serio
https://hifiwalker.com/blogs/dap-guides-tips/how-to-download-music-to-an-mp3-player-usb-microsd-guide
https://hifiwalker.com/blogs/dap-guides-tips/how-to-use-an-mp3-player-first-time-setup-and-playback
https://hifiwalker.com/blogs/dap-guides-tips/mp3-player-review-2026-h2-mini-full-specs-sound-test-verdict
https://hifiwalker.com/blogs/dap-guides-tips/h2-mini-audio-format-guide-flac-dsd-pcm-optimization-2026
https://hifiwalker.com/blogs/dap-guides-tips/h2-mini-troubleshooting-common-issues-quick-fixes-2026
https://hifiwalker.com/blogs/dap-guides-tips/hifi-walker-h2-mini-vs-h2-touch-which-compact-player-wins-in-2026
https://hifiwalker.com/blogs/dap-guides-tips/hifi-walker-brand-guide-2026-every-music-player-model-ranked-and-reviewed
https://hifiwalker.com/blogs/dap-guides-tips/native-dsd512-on-a-dap-h20-ultra-dac-chip-architecture-home-listening-performanc
https://hifiwalker.com/blogs/dap-guides-tips/h20-ultra-hi-res-dap-with-usb-dac-real-audiophile-proof-in-2026
https://manuals.plus/ae/1005010065992283 (403; search snippets only)
https://manuals.plus/asin/B0DFQC7M8P (403; search snippets only)
https://manuals.plus/asin/B0FJ1NF7WF (403)
https://manuals.plus/asin/B0DCF9M418.pdf (downloaded; no text layer)
