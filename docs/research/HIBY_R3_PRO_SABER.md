# HiBy R3 Pro Saber (2020) and R3 Pro Saber 2022: research for its player definition

Researched 2026-12-05. For "HiBy R2 II, R3 II and R3 Pro II players" (#34),
as an older sibling on the same platform. No one on the project has one,
so every fact here needs a device check. No definition yet.

Each fact is labelled:

- **HiBy** — HiBy's own guide, FAQ, spec page or store page.
- **Users** — reviews, retailers and forum posts.
- **Source code** — named project.
- **Unknown** — nothing found; goes on the device checklist below.

**Two players share the name.** The original R3 Pro Saber (2020) uses
dual ES9218P DACs. The "R3 Pro Saber 2022" (sold in Japan as the "New R3
Pro Saber") uses dual ES9219 DACs, an FPGA with two clocks, 5 GHz Wi‑Fi
and more output power. Both run HiBy OS on the **Ingenic X1000E**, the
same platform as the R2 II and R3 II (2023) in HIBY_R2_R3_II.md, not the
R1's X1600E. HiBy has one guide ("HiBy R3PRO Saber") and no separate
guide for the 2022 model; its spec page describes the 2020 hardware.

## 1. The player in one paragraph

- **HiBy (spec):** Ingenic X1000E, HiBy OS on **Linux 3.10.14**, 64 MB
  RAM, 1 Gbit (128 MB) system flash. **No internal music storage**: one
  microSD slot, up to **2 TB**. 360×480 LCD touchscreen. 1600 mAh battery.
  USB‑C (USB 2.0).
- **HiBy (2022 spec page):** same X1000E and HiBy OS; DAC changed from
  dual ES9218 to dual ES9219; Wi‑Fi 2.4 and 5 GHz; Bluetooth 5.0.
- **Released:** original on sale late July 2020 in Japan, about 23,000
  yen (PhileWeb, AV Watch). 2022 model on sale 2022‑12‑02 in Japan, about
  33,000 yen (AV Watch); US price $209 (HiFiGo, Headfonia).
- **In production?** **HiBy:** the guide lists the original R3PRO Saber
  as "production and sales suspension". **2022 model: Unknown.** Users
  report a stock shortage in January 2023. HiBy's newer R3 Pro II (2025,
  X1600E) looks like its replacement, but nothing official says so.
- **Popularity (Users):** a long Head-Fi R3 Pro thread (140+ pages)
  covers the Pro, Saber and Saber 2022. Headfonia gave the 2022 model a
  "Recommended Buy". Mid-popular budget player, now likely mostly second
  hand.

## 2. Connecting to a Mac

- **HiBy (guide):** USB mass storage. *Settings → System → USB mode*:
  **Storage** (drive) or **Audio** (USB DAC, UAC2). The port can also be
  USB OTG (read a USB drive, drive a USB DAC). No MTP mentioned.
- **HiBy (guide):** a *USB current limit* option exists for phones; with
  it off, a computer can power and charge the player.
- **Users:** a Mac only sees the drive with USB mode on Storage, not
  DAC/Audio (Head-Fi, R3 Pro). Same idea as the R1's "Device" setting.
- **File systems (HiBy):** FAT32, exFAT, NTFS; MBR or GPT. macOS can't
  write NTFS; HiBy recommends exFAT on a Mac.
- Drives: one (the card). No internal drive. Volume name is the card's
  label (nothing says otherwise).
- **USB vendor ID, product ID, strings, SCSI vendor/product: Unknown** for
  both models. Not in linux-usb.org usb.ids (HiBy's `0x32BB` is not listed
  there at all). Probably HiBy's `0x32BB` like the R1 and R3 Pro II
  (which show `0x0101` and disk "… U-DISK"), but the X1000E firmware is
  older and may use different IDs or a generic Ingenic gadget. Note that
  the stock R1 showed **no USB strings** (HIBY_R1.md); the Saber may also.
- **Mac quirks: Unknown.** No Saber-specific Mac mount fix found (the R1
  and R3 II (2025) needed one, but those are X1600E players).
- **HiBy (guide):** also *Import Music via Wi‑Fi* (a web upload page).
  **Users / CVE:** CVE‑2022‑34496 is an unrestricted file upload in that
  web server on R3 Pro / R3 Pro Saber firmware 1.5–1.7. Not used by
  QueueSync, but worth knowing.

## 3. Folder layout

- **HiBy (guide, FAQ):** `screensavers/` (case-sensitive, at most 16
  jpg/png, about 1024 px), `radio.txt` (custom internet radio, UTF‑8, one
  "name,URL" per line), firmware `*.upt` in the card root.
- **Users:** `playlist_data/` at the card root, made when you save a
  playlist on the player (some say when you mount it); `.m3u` files go
  there.
- Music: any folders; the player browses by folder and by tags.
- **Unknown:** where the stock library database lives, other hidden
  folders, whether `._*` / `.DS_Store` files show up as songs.

## 4. Music

- **HiBy (spec):** DSD (DSF, DFF, SACD ISO) to DSD256; WAV, FLAC, AIFF,
  **Apple Lossless** to 384 kHz/32‑bit; WMA Lossless 96/24; APE (by mode,
  96–384 kHz); DXD; lossy MP3, OGG, WMA, **AAC**. MQA 16x.
- **HiBy (X1000E FAQ):** file types mp3, wav, flac, ape, wma, ogg, **m4a**,
  aac, mp2, aif, aiff, dsf, dff, iso (no DST ISO).
- **Users (AV Watch, 2022):** also lists Opus. Not in HiBy's lists;
  **Unknown** for sure.
- So all five formats Apple's apps give (MP3, AAC, ALAC, AIFF, WAV) are
  listed.
- **Tags (HiBy FAQ):** ID3v2 first, then APEv2, then others. MP4 and
  Vorbis tags not described. Album artist, disc number, compilation and
  sort tags: **Unknown.**
- **Browse (HiBy):** all songs, folders, albums, artists, genres. Sorting
  is fixed: numbers, then letters (capitals first), then pinyin; albums
  by album ID first (FAQ). *Play through folders* option.
- **Library scan (HiBy):** *Music update mode* Manual or Automatic;
  Automatic rescans when a card is inserted or USB connects. Manual:
  *Update database*.
- **Track limit (HiBy FAQ for X1000E):** **5,800** tracks (6,200 with
  CUE); lowered because 8,000 ran out of memory. **Users (one review):**
  about 20,000 songs. They disagree; trust HiBy's lower figure.
- **Gapless (HiBy):** a gapless option exists; FAQ says it's meant for
  PCM files split from one source with the same format; not DSD.
- **Users:** v1.3 fixed scan/playback hangs (original R3 Pro).
- Path or name length limits, characters it can't show: **Unknown.**
  Garbled tags come from encoding vs system language (FAQ).

## 5. Playlists

- **HiBy (guide):** on-player playlists, "I like", recently played (last
  50), recently added; *Add to song list*. No limit on songs per playlist
  (FAQ). The guide says **nothing about `.m3u` files**.
- **Users (Head-Fi, R3 / R3 Pro / Saber 2022):** `.m3u` files in
  `playlist_data/` show up after *Load playlist*. Reported problems:
  "playlist couldn't be found", "same name already exists"; one user had
  to change `/` to `\` (on an RS2); one had to put the track number before
  the file name. One Saber 2022 owner on firmware 2.0 used `.m3u` in
  `playlist_data` but called the handling poor.
- **Unknown:** `.m3u8`, encoding/BOM, relative vs `a:\` absolute paths
  (the X1600E FAQ's rules may or may not apply), forward slashes, line
  endings, `#EXTM3U`/`#EXTINF`, automatic load.
- Verdict: playlists probably work like the R1's (same `playlist_data`
  folder name), but **unverified on X1000E**. Same open question as the
  R2 II and R3 II (2023).

## 6. Album art

- **HiBy (guide):** embedded and external; png, jpg/jpeg, bmp; about
  1024×1024 max. Order: same name as the song file, a file named after
  the folder, `cover` or `front`, then embedded.
- **HiBy (X1000E FAQ):** a different order: embedded first, then same
  name, `front`, `cover`, `folder`. Sizes: JPG no stated limit, PNG and
  BMP 2048×2048.
- Either way `cover.jpg` is read. **Suggestion:** `cover.jpg` at 500 px,
  as for the R1. Progressive JPEG: **Unknown.**

## 7. Audiobooks

- **HiBy:** no audiobook mode. *Resume after power-off* only (last song).
  Playback speed control exists (guide). `.m4b`: **Unknown** (not in any
  format list). Audiobooks **off**.

## 8. Podcasts

- None. **Off.**

## 9. Video

- No video playback in any guide, spec or review. **Off.**

## 10. Photos

- No photo viewer. Images only for covers and screensavers. **Off.**

## 11. Other

- **Lyrics (HiBy):** `.lrc` with the same name in the same folder, and
  embedded lyrics; UTF‑8 or UTF‑16.
- **E-books (HiBy):** `.txt` only.
- **Play counts / ratings:** only "I like" favourites and recently
  played, kept inside the player. Nothing a Mac can read: **Unknown**.
- **Wi‑Fi / streaming (HiBy, Users):** Tidal, Qobuz, internet radio,
  DLNA, AirPlay receiver, HiByLink phone remote, Wi‑Fi music import.
- **Bluetooth (HiBy):** 5.0, two-way; sends UAT, LDAC, aptX, AAC, SBC;
  receives SBC, AAC, LDAC, UAT.

## 12. Firmware

- **HiBy:** update over Wi‑Fi, or put a `*.upt` file in the card root and
  choose *TF card upgrade*. Forced upgrade: hold volume while powering on
  (Saber guide; the R3 Pro guide says play/pause + power). Version under
  *About* (model, version, build time).
- **File name: Unknown** (the plain R3 uses `r3.upt`; HiBy says don't
  rename). HiBy's Saber firmware page was empty when fetched.
- **Users:** versions mentioned for the Saber line: 1.3 (scan fix), 1.4
  and 1.5 (some "checksum error" failures), 1.7, 1.9 ("for r3 pro saber
  2022"), 2.0 (some report problems), 2.01 beta. Dates and which model
  each is for: mostly **Unknown**. Original and 2022 likely have separate
  firmware (different DACs).
- **Custom firmware:** none found. Rockbox has experimental ports only for
  the X1600E R1 and R3 Pro II; Sonix Player is X1600E only.

## 13. What this means for QueueSync

- Content kinds: music **on**; playlists **tentative** (`.m3u` in
  `playlist_data/`, R1 style) until a device check; audiobooks, podcasts,
  video, photos **off**.
- Art: `cover.jpg` at 500 px.
- Formats: all Apple formats listed (MP3, AAC, ALAC, AIFF, WAV).
- Library cap: 5,800 tracks. QueueSync should warn above that.
- Recognition: USB IDs unknown. Fallback is card layout (`playlist_data/`,
  `radio.txt`, `screensavers/`, `*.upt`), which is the same on every HiBy
  OS player, so it can't tell Saber from R1 or R3 II.
- Connect steps: "System → USB mode: Storage".
- Sibling players: one **X1000E HiBy OS** definition could cover the R3
  Pro Saber, R3 Pro Saber 2022, R3 Pro, R3, R2, R2 II and R3 II (2023):
  same FAQ, same limits, same folders. Keep it separate from the X1600E
  (R1, R3 II 2025, R3 Pro II) definition until playlists are checked.
- Lower priority than #34's current models: the original is out of
  production and the 2022 model probably is too.

## 14. Device checklist

1. USB vendor/product ID, manufacturer/product/serial strings, SCSI
   vendor/product for both Saber models (System Information on a Mac).
2. `.m3u` vs `.m3u8`, BOM, relative paths from `playlist_data`, `a:\`
   absolute paths, forward slashes, CRLF/LF, `#EXTINF`; automatic load or
   *Load playlist* only.
3. AAC and ALAC `.m4a` from Apple Music play and show tags; album artist,
   disc number, compilation.
4. Real track limit (5,800 vs 20,000).
5. Does it mount on current macOS with no fix? Any `._` files listed?
6. Folders the player makes on a fresh card; where the library database
   lives.
7. Firmware file name and latest version for each model.
8. `.m4b` and Opus playback.

## 15. Sources

https://guide.hiby.com/en/docs/products/audio_player
https://guide.hiby.com/en/docs/products/audio_player/hiby_r3pro_saber/guide
https://guide.hiby.com/en/docs/products/audio_player/hiby_r3pro_saber/spec
https://guide.hiby.com/en/docs/products/audio_player/hiby_r3pro/guide
https://guide.hiby.com/en/docs/question/audio_player/x1000_r
https://store.hiby.com/pages/hiby-r3-pro-saber-2022-specifications
https://store.hiby.com/pages/download
https://av.watch.impress.co.jp/docs/news/1459012.html
https://www.phileweb.com/news/d-av/202007/16/50741.html
https://hifigo.com/blogs/news/four-new-updates-with-all-new-hiby-r3-pro-saber-2022-budget-hi-res-audio-player-redefined
https://moonstarreviews.net/hiby_r3pro_saber/
https://www.head-fi.org/threads/hiby-r3-pro-portable-bluetooth-dap.916299/
https://www.head-fi.org/threads/the-hiby-r3-i-removed-info-on-earlier-r3-versions-added-r3-ii-specifications.872288/page-432
https://www.head-fi.org/showcase/hiby-r3-pro-saber-2022-dap.26276/reviews
https://jamesbrine.com.au/cve-2022-34496-information/
https://raw.githubusercontent.com/usbids/usbids/master/usb.ids
