# iBasso Android DAPs (DX170 to DX340): research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md`; only what is iBasso-specific is here.

Labels: **iBasso** (maker manuals, product pages), **Users** (Head-Fi, reviews), **Source code**, **Unknown**.

**Section 13 (2026-12-10) read iBasso's manuals and replaces much of what follows.**

Coverage is thin. iBasso's PDF manuals couldn't be read when this was written. Head-Fi blocked fetching. Most facts below come from search-result summaries of manuals and Head-Fi threads, so treat them as leads. Several models were not covered at all.

## 1. The players in one paragraph

iBasso makes Android DAPs that also have **Mango OS**, a separate, light, music-only mode (no apps, no streaming, local playback and USB DAC only). **Users (review summary):** Mango OS allows only local playback from the SD card and USB DAC mode. Which models have the dual OS: DX220 and newer, per forum posts (the DX180 may be Android only: **Unknown**, one source did not mention Mango for it). The DX240 is on Android 9, the DX320 on Android 11, the DX180, DX260 MK2 and DX340 on Android 13 (**Users/reviews**). All have one microSD slot, up to 2 TB on the new ones.

## 2. Models

| Model | Android | Internal | Card | In production | Price |
|---|---|---|---|---|---|
| DX170 | Unknown | Unknown | Unknown | Unknown (older) | Unknown |
| DX180 | 13 (reviews) | Unknown | Unknown | Yes (2025 listings) | about 78,000 yen (Japan est.) |
| DX240 | 9 (review) | Unknown | microSD | Unknown, older | about $950 |
| DX260 / MK2 | 13 (MK2, B&H) | 128 GB (MK2, B&H) | 1 slot, up to 2 TB | MK2 sold in 2026 | about $949 |
| DX300 | 11 (head-fi thread title) | Unknown | Unknown | Unknown | Unknown |
| DX320 / MAX | 11 (review) | Unknown | Unknown | Described as discontinued predecessor of the DX340 | Unknown |
| DX340 | 13 | 256 GB | microSD up to 2 TB (one source) | Yes (Jan 2025 Japan, 2026 US/UK) | $1699 / 1499 pounds |
| DX340 MAX (limited) | 13 | Unknown | Unknown | Limited run of 688 | about 620,000 yen |

Popularity: Head-Fi has long active threads for the DX220, DX260 and DX260 MK2 (**Users**). iBasso is a mid-size audiophile brand; reviewed by Headfonics, Headfonia.

## 3. Connecting to a Mac

- **iBasso (DX260 and DX320 manuals, via search summary):** the manual says that connected to a computer, the player works as a card reader or external storage. The wording is generic and the mode name was not read.
- **iBasso (DX260 manual table of contents):** Mango OS has an **MTP** section. That suggests Mango OS file transfer is MTP, not a drive. **Unknown** for certain.
- **Users:** a DX260 owner on a Mac said Android File Transfer is needed (MTP). Another reported the Mac would not recognise the card once it was removed and put in a reader, though it was exFAT (no answer found). On the older DX220, a Mac user said the Mac saw the microSD as a drive.
- **Answer to the key question:** Mango OS offering USB mass storage is **Unknown**; the evidence leans to MTP only. A card reader is the dependable route.
- **USB vendor/product IDs, strings, SCSI disk strings: Unknown for every model.** Not found in any source.
- File systems and partition layout: **Unknown**. Reports mention exFAT cards.

## 4. Folder layout

- Android side: standard MediaProvider folders (see general note). **Unknown** which extras iBasso's own app creates.
- **Mango OS:** folder rules **Unknown**. It scans the SD card (**Users**).
- Never touch: `Android/`, `LOST.DIR/`, and any Mango database/cache files (names **Unknown**).

## 5. Music

- **Unknown** in detail. iBasso's players are Hi-Res, so FLAC, ALAC, WAV, DSD are expected (**Unknown**, not verified).
- **Users:** Mango OS library scan has stalled, crashed, or stopped around 20% on some SD cards. Suspected causes: huge or badly tagged album art, invalid characters in tags or names. One user said an older firmware scanned fine. **iBasso (DX220 1.19.324 notes, via thread):** firmware improved Mango OS scanning.
- Scan trigger (auto or manual), gapless, tag handling (album artist, disc, sort): **Unknown**.

## 6. Playlists

- **iBasso (DX120 manual, via search summary):** the player supports M3U playlists and describes import and export.
- **iBasso (DX220 1.19.324 notes):** a fix for some M3U files that could not be imported in Mango OS. **Users:** m3u files then populated Mango playlists; a playlist built earlier still failed until rebuilt.
- **Users:** Mango playlists were lost after a rescan or firmware update; Android still showed its own.
- Folder, path style, encoding, extension: **Unknown**. Mango and the Android app likely keep separate playlists (**Users** hint, not confirmed).

## 7. Album art

- **Users (DX220):** one user said `cover.jpg`, even resized to 800x800, was not picked up by Mango after a rescan; another said `Cover.jpg` in each album folder worked. Conflicting.
- **Users (DX260 MK2):** covers vanished again after a library scan.
- Embedded art is the safer choice. Size limits: **Unknown**.

## 8. Audiobooks, podcasts, video, photos, other

- Audiobooks in Mango OS: **Unknown**. Android side follows the general note.
- Podcasts: **Unknown**.
- Video and photos: Mango OS is music only (**Users**), so no. Android mode follows the general note; per-player gallery **Unknown**.
- Lyrics, play counts: **Unknown**. Wi-Fi/Bluetooth: present (Android).

## 9. Firmware

- Updates over Wi-Fi or from a file (per model; **Unknown** exact steps). Versions seen: DX220 1.19.324 (Dec 2021), DX260 2.02, DX260 MK2 1.01. Dates for others **Unknown**. No custom firmware like Rockbox known (**Unknown**).

## 10. What this means for QueueSync

- Treat iBasso as the Android base definition (card reader, `Music/`, relative m3u) with an iBasso override.
- Do not claim the USB cable works; steer owners to the card reader.
- Mango OS playlists and art are unreliable per users: use embedded art; tell owners to test one playlist.
- No USB IDs to recognise: use card layout (`Android/` plus standard folders).
- Siblings: DX180, DX240, DX260/MK2, DX320, DX340 can share one definition.

## 11. Device checklist

- [ ] Does Mango OS offer USB mass storage, or MTP only? Does Android mode?
- [ ] USB IDs and strings in each mode, per model.
- [ ] Card file system and partition table the player makes.
- [ ] Mango OS: playlist folder, path style, extension, BOM, how it imports.
- [ ] Mango OS: art file names and size limits; does a rescan lose art?
- [ ] Mango OS: audiobook handling and resume; podcasts.
- [ ] Mango scan crash causes (large art, odd characters).
- [ ] Do `._*` and `.DS_Store` files appear as tracks in Mango?
- [ ] Do ALAC `.m4a` files from Apple Music play in both modes?
- [ ] Which models have Mango OS; Android versions and production status for DX170, DX300, DX320.

## 12. Sources

https://ibasso.com/uploadfiles/download/DX260userguide.pdf
https://cdn.shopify.com/s/files/1/1791/0383/files/DX320usermanual.pdf
https://www.easylounge.com/pdf/Produits/0e46a904-faa1-45cf-a5e8-1b9359ea7bfe/DX120userguide.pdf
https://www.head-fi.org/threads/dx220-a-new-view-to-your-music-latest-fw-1-19-local-link-for-user-guide-1st-page.898388/page-887
https://www.head-fi.org/threads/dx260-digital-audio-player-a-new-avenue-to-your-music-preorders-have-started-easily-replaceable-battery-new-firmware-update-2-02.971180/page-52
https://www.head-fi.org/threads/dx220-thread-for-software-requests.906199/page-7
https://www.bhphotovideo.com/c/product/1899125-REG/ibasso_dx260mk2_sbl_dx260_mk2_hi_res_digital.html
https://www.audiophile-heaven.com/compare/ibasso-dx240-vs-ibasso-dx260-mk2
https://headfonics.com/ibasso-dx320-review/5/
https://www.phileweb.com/review/article/202607/13/6591.html
https://www.avnirvana.com/threads/ibasso-audios-dx340-dap-features-dual-operating-systems-swappable-amps.16527/latest
https://www.stereonet.com/news/ibasso-dx340-takes-the-fight-to-astell-kern-and-fiio

## 13. Re-check, 2026-12-10 (before writing the definition)

iBasso's manuals opened: DX170, DX180 and DX120 read in full; DX240, DX300
MAX and DX340 read by a research agent, which also gave DX260, DX320 and DX270
facts without opening them again. **Not read:** DX160, DX220, DX220 MAX, DX300
and DX320 MAX; their Android versions come from listings and reviews.

- **App:** Mango Player. Mango OS, the separate music-only mode, is in the
  DX240, DX300 MAX and DX340 manuals (and, from the agent's memory, the DX260,
  DX270 and DX320). The DX170's and DX180's don't show it.
- **Android:** DX170 11, DX180 13, DX240 9, DX300 MAX 9, DX340 13; DX320 11
  (review); DX260 MK2 13 (retailer); DX160, DX220 and DX220 MAX 8.1 (listings).
- **The DX120 isn't Android:** its manual says Mango OS, with two card slots
  and a real USB card reader mode. Left out; it could be a player of its own.
- **Formats:** every manual read lists APE, FLAC, WAV, WMA, AAC, ALAC, AIFF,
  OGG, MP3, DFF, DSF and DXD. All six of QueueSync's play.
- **Scan:** Settings › Media Scan › SD card › Start (DX180, DX340), with
  switches for songs under 30 seconds, files under 500 KB and **Scan M3U
  Playlist**. The pictures show them off; the defaults aren't stated. The
  DX170's manual doesn't show the page. HiFi Oasis's DX180 review (that part
  seen only as a summary): no automatic scan.
- **Playlists:** M3U in the DX170, DX180, DX240 and DX300 MAX manuals, M3U and
  M3U8 in the DX340's. Folder and paths aren't documented. The same review
  summary says relative paths list songs twice, and to copy the form the app
  exports, such as `Music/Lossless/…`. A relative `.m3u` at the **top of the
  card** has lines in that same form, so that's what QueueSync writes;
  **nobody has confirmed it avoids the duplicates.** A DX120 owner needed
  `/mnt/external_sd/Music/…`.
- **Covers:** not documented. twister6's DX320 review shows embedded artwork,
  and owners disagree on `cover.jpg` (§7), so embedded.
- **USB:** File Transfer is MTP; the manual sends Mac owners to Android File
  Transfer. Card reader only.
- **Card:** one microSD slot; up to 2 TB on the DX180 and DX240.
- **Not found:** file systems on the Android models, `.m4b`, resume, `._`
  files. Head-Fi and Headfonics refuse automated reading.

Manuals: https://ibasso.com/uploadfiles/download/DX180userguide.pdf,
https://ibasso.com/uploadfiles/download/DX170usermanual.pdf,
https://ibasso.com/uploadfiles/download/DX340userguide.pdf,
https://cdn.shopify.com/s/files/1/0024/1788/5248/files/DX240usermanual.pdf,
https://cdn.shopify.com/s/files/1/0024/1788/5248/files/DX300Maxusermanual.pdf,
https://ibasso.com/uploadfiles/20181010/201810101813547040.pdf (DX120).
Reviews: https://www.hifioasis.com/reviews/ibasso-dx180-review/,
https://twister6.com/2022/08/15/ibasso-dx320/3/
