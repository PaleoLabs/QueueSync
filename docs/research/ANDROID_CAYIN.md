# Cayin Android DAPs: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on `ANDROID_GENERAL.md` (Android card basics, MediaStore, `.nomedia`, adopted storage); that is not repeated here.

Labels: **Cayin** (maker's own site/notes), **Users** (reviews, forums, retailers), **Source code**, **Unknown**.

**Section 15 (2026-12-11) read Cayin's guides and firmware notices and replaces much of what follows.**

Coverage is thin. Head-Fi blocks fetching (security check page), so Head-Fi facts come only from search-result snippets. No Cayin manual text was readable. Treat playlist, art and audiobook answers as leads.

## 1. The players in one paragraph

Cayin (Chinese maker, Cayin Audio) sells Android DAPs from its N-series, plus the non-Android iDAP-8 streamer (home unit, not portable; not a card player). Every player below runs a customised Android with a card slot (Cayin calls it a TF slot). Cayin's player apps: its own **Cayin Music** app and a preinstalled **HiBy Music** app (**Users**: a built-in system app on the N6ii and N7; one user could not uninstall it). So the HiBy playlist rules from the HiBy notes may apply when the owner uses HiBy Music. No non-Android Cayin portable DAP was found (**Unknown**; the older N3 and N3Pro are not covered).

Popularity (**Users**, honest view): Cayin is a respected but mid-sized audiophile brand. Head-Fi threads for the N6ii, N7, N8ii, N3Ultra and N30LE run to hundreds of pages. That is well below FiiO (far larger volume and price range) and about level with Shanling and HiBy in the premium tier. Cayin is mainly known for tube and Nutube hybrids and modular designs, at higher prices. Worth supporting through the shared Android definition, not before FiiO, HiBy and Shanling.

## 2. Models

| Model | Android | Chip / RAM | Internal | Card | Price | In production |
|---|---|---|---|---|---|---|
| N6iii | 12 (Cayin says HiBy-based "DTA" OS) | Snapdragon 665, 6 GB | 128 GB | 1 microSD, up to 2 TB | about $1,299 to $1,499 (retailers differ) | Yes (**Users**, on sale late 2026) |
| N7 | 12 (French retailer) | Snapdragon 665, 4 GB (one retailer only) | 64 GB | microSD, up to 1 TB | **Unknown** | Probably yes (April 2026 review exists); **Unknown** |
| N8ii | 9 | Snapdragon 660, 6 GB | 128 GB | microSD, up to 1 TB | **Unknown** | **Unknown**; N8iii (April 2026, $3,999, limited to 1,000) is the new flagship |
| N3Ultra | 8.1 | Snapdragon 425, 2 GB | **Unknown** | microSD, up to 1 TB | $529 launch | Yes (still listed) |
| N30LE | **Unknown** | Snapdragon 665, 8 GB | 256 GB | microSD, up to 512 GB (forum post) | **Unknown** | Limited edition (30th anniversary); **Unknown** |

- **N6iii** (**Users**): modular, swappable audio motherboards (C201, E203, R202). Google Play preinstalled. Announced mid-2025.
- **N7** (**Users**): Moon Audio lists the 64 GB internal as a drawback.
- **N8ii** (**Users**): Google Play preinstalled. Older Android 9 base.
- **N3Ultra** (**Users**, retailers): vacuum-tube hybrid with two JAN6418 tubes, **no Wi-Fi or Bluetooth** (retailer listing). Firmware v1.1 to v1.4 (April to November 2024); **Cayin** says updates come as a zip file on the card (do not unzip), battery at least 30%, card with over 2 GB free, remove other cards first. Because it has no wireless, the card (or a USB cable) is the only way to get music on it.
- **N30LE** (**Cayin**): firmware v1.4 on Cayin's support page; OTA v1.2 reported by users.
- Android 8.1 and 9 devices predate Android 10, so `Audiobooks/` and the new scanner rules in `ANDROID_GENERAL.md` section 12 do not apply to the N3Ultra and N8ii (they use the old scanner).

## 3. Connecting to a Mac

- **Users:** these players use Android's USB menu: the notification panel opens a USB preferences page where the owner picks the mode (File Transfer, i.e. MTP, and others). That means **MTP, not mass storage**, on N6ii, N7 and later. No mass-storage or "disk mode" switch was found for any model. **Unknown** for the N3Ultra and N30LE; check on a device.
- **Users:** the Mac tool Android File Transfer works only sometimes ("hit and miss" per one N7 owner). Moon Audio and Cayin guides point at it; the player's USB data mode must be on. One older (N5ii) user had to accept a USB storage prompt first.
- **Users (N7):** a charge-only USB setting hides the device; choose data.
- **USB IDs:** **Users (one driver-database listing, treexy.com):** N8ii hardware ID `VID_2D87&PID_0009`, manufacturer Cayin. That points to vendor `0x2D87` for Cayin, but this is the Windows USB-audio mode and one third-party listing. **Unknown** for N6iii, N7, N3Ultra, N30LE and for the MTP mode IDs; also manufacturer, product, serial and SCSI strings. Not needed for card-reader sync anyway: a card reader has no USB IDs.
- File system: **Unknown** for what each player makes (FAT32 or exFAT likely; MBR likely). **Users** report 1 TB and 2 TB cards, so exFAT.
- Because card-reader sync is the target, this section is mostly "use the reader" (#69).

## 4. Folder layout

- **Source of truth:** the standard Android layout (`ANDROID_GENERAL.md` section 3). Songs in `Music/`.
- **Cayin:** **Unknown** whether Cayin Music keeps its own folder or file on the card (no maker file was found). HiBy Music (preinstalled) uses a `HibyMusic` folder on the card for playlists and its own data (**Users**, HiBy R6 Pro II and RS6 posts). Do not touch it.
- **Users:** one N7 owner mentioned a `Cover` album file and `.dsdid`-style sidecars (post about DSD and cover transfer); details **Unknown**.
- The card is recognised as Android by `Android/` plus standard folders (see general note); then ask which Cayin model.

## 5. Music

- **Users:** Cayin Music reads about 7,000 tracks from a test card in under five minutes (one review). The scan covers the card; it is a MediaStore-style scan plus the app's own.
- **Users:** gapless is done in the player app; HiBy Music supports it. An N8ii user had playback problems with gapless on a 1 TB card (probably the app, not the card).
- **Unknown:** formats, sample-rate and bit-depth limits, tags read, DSD rules, name-length limits, ALAC from Apple Music. These Cayin models are high-end, so FLAC, ALAC, DSD and WAV playback is very likely, but nothing was confirmed. Apple Music `.m4a` AAC and ALAC: **Unknown**, to check.

## 6. Playlists

- **Users (N5ii, older):** an owner was told to copy the `.m3u` to the **root of the SD card**. Not confirmed on current models.
- **Users (N5ii):** building a playlist from a folder on the card meant adding songs one at a time (the bulk add did not recognise the files).
- **Users (N7):** Cayin Music crashed on a playlist; exporting and re-importing it in **HiBy Music** fixed it. So HiBy Music is the safer app.
- **Users (HiBy, other players):** HiBy Music imports `.m3u` from a `HibyMusic` folder on the card via *Playlists → Import*. On the HiBy RS6 the folder is `/HibyMusic/Playlist`; it differs per model. HiBy R3 reports relative paths in m3u.
- **Unknown (everything else for Cayin):** which folder Cayin Music scans, relative vs absolute paths, BOM, line endings, `.m3u8`, `#EXTINF`, size limits, auto vs manual import, where its own playlists are saved (probably app storage, not the card).
- **For QueueSync:** treat a Cayin player as "Android + HiBy Music". Default to relative `.m3u`, UTF-8, in `HibyMusic` or the card root, with a manual import step in the app. The folder name is **Unknown** until checked.

## 7. Album art

- **Unknown** for Cayin Music. **Users:** the N7 thread asks about copying a cover file along with DSD files, so folder art is probably used. General Android advice applies: embedded art plus `cover.jpg`. Size and progressive JPEG limits: **Unknown**.

## 8. Audiobooks, podcasts

- **Unknown.** HiBy Music's audiobook behaviour was not researched here. On Android 10+ players (N6iii, N7, N30LE probably) `Audiobooks/` is the right folder (general note). On Android 8.1 and 9 (N3Ultra, N8ii) assume music; resume behaviour **Unknown**. Podcasts: **Unknown**.

## 9. Video and photos

- **Unknown.** The N6iii, N7 and N8ii have Google Play and Android's video and gallery apps, so video in `Movies/` and photos in `Pictures/` follow the general note. The N3Ultra's small screen and old Android make video unlikely to be useful; **Unknown**.

## 10. Other

- Wi-Fi and Bluetooth on all but the N3Ultra (no wireless at all). Streaming apps via Google Play on N6iii, N7, N8ii (**Users**). N3Ultra has no Play Store claim found (**Unknown**).
- Lyrics, play counts, ratings written to a file: **Unknown**. Probably in app storage, not readable from a card.

## 11. Firmware

- **Cayin:** N3Ultra v1.1 (April 2024) to v1.4 (November 2024); installed from a zip on the card. N30LE v1.4 on Cayin's support page; OTA updates exist. Versions for N6iii, N7, N8ii: **Unknown**.
- **Users:** a HiBy Music app update to 2.1.2 broke the app on an N7 and an N8ii; reinstalling and re-configuring fixed it. Warns that app updates can reset the library settings.
- Custom firmware (Rockbox etc.): none found.

## 12. What this means for QueueSync

- Cayin DAPs fit the shared "Android card" definition with a Cayin override; no USB definition is needed, since the card reader has no IDs.
- Music to `Music/`; audiobooks to `Audiobooks/` only for Android 10+ models (N6iii, N7, and N30LE if it is 10+).
- Playlists: relative `.m3u`, with a manual import in HiBy Music (preferred) or Cayin Music. The folder is a guess until the checklist is done.
- Never touch `HibyMusic/`, `Android/`, `LOST.DIR/`.
- The N3Ultra and N8ii are on old Android, so the old media scanner applies; a rescan may be needed.
- Owners with MTP-only players need the reader; Cayin's own guide still recommends a Mac tool that is unreliable.
- Priority is low next to FiiO, HiBy and Shanling; do it as part of the shared Android base.

## 13. Device checklist

- [ ] Which app does the owner use: Cayin Music or HiBy Music? What is the default?
- [ ] Playlist folder and import steps in Cayin Music; same for HiBy Music on a Cayin.
- [ ] Relative paths, `.m3u8`, BOM, CRLF, `#EXTINF` in both apps.
- [ ] Does any Cayin model offer USB mass storage or only MTP? (N3Ultra, N30LE especially.)
- [ ] USB IDs in MTP mode for each model (vendor `0x2D87` is a lead only).
- [ ] Android version of the N30LE.
- [ ] File system and partition table of a card formatted by the player.
- [ ] Supported formats, Apple Music ALAC `.m4a`, art file names and size limits.
- [ ] Audiobook behaviour and `Audiobooks/` handling on Android 8.1, 9 and 12.
- [ ] Whether Cayin writes any folder or database on the card.
- [ ] Prices and production status for N7, N8ii, N30LE.
- [ ] Do `._*` and `.DS_Store` files show up as tracks?

## 14. Sources

https://bloomaudio.com/collections/holiday-2026/products/cayin-n6iii-dap
https://apos.audio/products/cayin-n6iii-digital-audio-player
https://headfonics.com/cayin-n6iii-review/
https://www.head-fi.org/threads/cayin-n6iii-nothing-is-impossible-with-gen2-user-replaceable-audio-motherboard.974249/
https://www.head-fi.org/threads/971920/
https://apos.audio/products/cayin-n3ultra-triple-timbre-digital-audio-player
https://en.cayin.cn/newsDetails/10/24/646.html
https://www.headphonezone.in/products/cayin-n8ii
https://en.homecinesolutions.fr/p/29077
https://www.moon-audio.com/cayin-n7-dap-music-player-review
https://theheadphonelist.com/cayin-launches-30th-anniversary-n30le-dap/
https://www.head-fi.org/threads/969210/
https://www.head-fi.org/threads/cayin-n7-a-voyager-of-unexplored-frontier.966860/page-122
https://www.head-fi.org/threads/cayin-n7-a-voyager-of-unexplored-frontier.966860/post-17458653
https://www.head-fi.org/threads/cayin-n7-a-voyager-of-unexplored-frontier.966860/page-135
https://www.head-fi.org/threads/cayin-n5ii-android-based-master-quality-digital-audio-player.862763/page-192
https://www.head-fi.org/threads/cayin-n8ii-the-incredible-dap-with-rohm-dac-and-fully-bal-nutube.961041/page-369
https://treexy.com/products/driver-fusion/database/sound-video-and-game-controllers/cayin/n8ii/
https://en.cayin.cn/drive/9/18/740.html
https://www.head-fi.org/showcase/26376/
https://www.head-fi.org/threads/hiby-r6-pro-ii-2023-edition-launch-hype-thoughts-more.966836/page-106
https://moon-audio.com/howto-android-file-transfer
https://hometechnologyreview.com/cayin-n8iii-takes-on-astellkern-and-fiio-with-a-very-different-idea/

## 15. Re-check, 2026-12-11 (Cayin's guides)

**Cayin's download list has user guides for three Android players only:**
N6iii, N3Ultra and N30LE. All three are short quick guides (Chinese,
English, Japanese) with no text layer; every page was read as a picture. The
N8ii's guide was read from a German seller's copy of Cayin's. The N7, N8iii
and N6ii have firmware notices but no guide anywhere readable (an N7 copy on
manuals.plus is behind a bot check), so they aren't named; Other Android
player covers them.

- **Android:** N6iii and N30LE "Android 12" (spec tables); N8ii "Customized
  Android 9.0" and N7 "Customized Android 12" (Cayin's spec pages); N8iii
  Android 12. The N3Ultra's guide doesn't say; its update file is named
  `..._8.1_user_update.zip`. "DTA" is "Direct Transport Audio", which
  bypasses Android's resampling, not an OS: §2's "HiBy-based DTA OS" is wrong.
- **Apps:** "Cayin Music App ... preinstalled" (N6iii p.13, N30LE p.16, N8ii).
  HiBy Music is bundled on the N7 and N8ii (spec pages: "Cayin Music; HiBy
  Music"); the other guides don't mention it.
- **Formats:** the guides say only "all popular music file format". Cayin's
  N7 spec page is the one list: WAV, AIF/AIFF, FLAC, M4A (ALAC), MP3, AAC,
  OGG, OPUS, APE, WMA, DSD and MQA. Applied to the models named (same app;
  the N6iii and N30LE share its chip and Android 12), by the maintainer's decision: all
  six formats are on. The N7 itself stays unnamed (no guide read).
- **Card:** N6iii "tested with 2T TF cards"; N30LE 1.0 TB (§2's 512 GB is
  wrong); N3Ultra, N7 and N8ii up to 1 TB (the N8ii guide says tested with
  512 GB). No file system, and no formatting in the player. N30LE: "Turn off
  the player before inserting or removing the Micro SD Card".
- **USB:** a "Transfer file" / "File transfer" prompt (N6iii, N30LE, N8ii);
  Cayin never says MTP. The N3Ultra has a pull-down toggle with a "USB
  Storage" mode (p.16), so §3's "no mass-storage switch on any model" may be
  wrong for it; whether a Mac sees it as a drive is unknown. Card reader only.
- **Scan:** by hand in Cayin Music. N30LE p.15: the rudder icon or a swipe
  from the left opens the Application Menu with "Music scanning"; N6iii p.13
  "Scan for Music File" (Chinese: 扫描音乐, Scan Music); N3Ultra "Scan the
  Music", moved to "Music Settings" in firmware v1.1. Until a scan, songs
  show only under Folder. No guide says the card is scanned when it goes in.
- **Playlists, off:** nothing in any guide or firmware notice. Owners (search
  summaries only): the N5ii's `.m3u` at the top of the card; nothing for
  current models.
- **Covers:** the guides show album art and a "Cover and Lyrics Settings"
  menu, not where covers come from. Embedded, as the safest.
- **Owners (search summaries only):** N7, N3Ultra and N3Pro need a manual
  scan; an N7 owner says the scan skips files under 500 KB or 60 seconds at
  first.
- **Firmware (§11):** latest N6iii v1.7 (2025-12-16), N7 v1.6, N8ii V1.8EN,
  N6ii V2.6, N8iii v1.1, N30LE V1.5 (§11's v1.4 is out of date). Cayin says
  remove all storage devices before an N3Ultra update. No notice mentions
  scanning, playlists or file systems.
- **Not in any guide:** formats by name (but the N7's), file system,
  playlists, cover files, audiobooks and resume, a required music folder.

Sources: https://en.cayin.cn/technical/9/18.html (download list, through
`/service/get_technical.html`), guides
https://en.cayin.cn/uploads/news/20250411/82a02c165e69e6bd7e9e117b0500e0c4.pdf
(N6iii),
https://en.cayin.cn/uploads/news/20240412/9a9ea691fe0d1b1c04849114c1446ade.pdf
(N3Ultra),
https://en.cayin.cn/uploads/news/20230915/df72c0d3b55e43861cf2e6f14750b984.pdf
(N30LE),
https://www.projekt-akustik.de/mediafiles/Sonstiges/Hersteller/Cayin/Anleitungen/Cayin-N8ii-Bedienungsanleitung.pdf
(N8ii), firmware notices https://en.cayin.cn/drive/9/18/<id>.html, spec
pages https://en.cayin.cn/features/7/15/592.html (N7),
https://en.cayin.cn/features/7/15/560.html (N8ii),
https://en.cayin.cn/features/7/15/737.html (N8iii).
