# Lotoo PAW Gold Touch, Gold Touch Titanium, PAW GT2 and Mjolnir: research for their player definition

Researched 2026-12-05. For "Lotoo PAW players" (#42). Companion to
`LOTOO_PAW.md` (PAW Pico, 5000 MKII, 6000), which this note compares
against. No one on the project owns any of these, so every fact is
unconfirmed until a device check. Each fact is labelled:

- **Lotoo**: Lotoo's manuals (ManualsLib copies) or firmware notes as
  published by its Japanese distributor (Phile Web news).
- **Users**: reviews and forum posts.
- **Unknown**: nothing found; goes on the device checklist.

Lotoo's own site (lotoo.cn) was not reachable in the earlier research, and
Headfonia and Head-Fi refused fetching here, so their facts come from
search-result text only (marked "via search").

## Short answer: one family, one OS

- **Lotoo (Phile Web, 2019-08-02):** the PAW 6000 uses the same
  proprietary OS and touch panel as the PAW Gold Touch.
- **Lotoo (manuals):** the Gold Touch Titanium, GT2 and Mjolnir manuals
  describe the same UI as the 6000 manual: three built-in editable lists
  ("My Favorite", "Recent", "All Songs"), swipe to add a song or folder to
  a playlist, "update the database" after changing files, firmware in an
  `UPGRADE` folder at the card root, version under *Settings → Software
  version*.
- **Users (The Headphone List):** Mjolnir and GT2 both run **LTOS**,
  Lotoo's own non-Android system; the GT2 review names "LTOS 1.6".
- So the Gold Touch, Titanium, GT2 and Mjolnir all share the 6000's Lotoo
  OS family. One shared "Lotoo touch" definition is plausible; the
  differences are the card slot type and USB connector, not the software.

## 1. The players in one paragraph each

| | PAW Gold Touch | Gold Touch Titanium | PAW GT2 (Gold Touch 2) | Mjolnir |
|---|---|---|---|---|
| Released | Japan 2018-10-25 (Phile Web via search) | orders 2020-11-20, ship Dec 2020 (Phile Web) | Nov–Dec 2024; Japan 2024-12-20 (Phile Web) | announced Dec 2022; orders 2024-01-17 (Phile Web) |
| Price | $3,199 (Headfonia, Headfonics via search); ¥450,000 Japan | ¥550,000 ex tax (Phile Web) | $3,200; ¥462,000 | $6,999 (The Headphone List); ¥1,485,000 |
| Units | regular | **999 worldwide**, limited | regular | **600 worldwide**, limited |
| Still made? | **Unknown**; the GT2 is its successor, so probably not | No (limited run) | **Yes**, current flagship (assumed; no discontinuation found) | No (limited run, ¥1.32M still listed at e-earphone) |
| DAC | AK4497EQ + AK4137EQ | same as Gold Touch | AK4191EQ + 2× AK4499EX, AK4137EQ | AK4499EQ |
| CPU | **Unknown** | **Unknown** | separate MIPS and ARM processors plus a DSP (The Headphone List) | NXP i.MX6ULL, ADI Blackfin BF706 DSP, an Ingenic chip (The Headphone List) |
| Screen | 3.77" IPS 800×480 touch | same | touch | touch |
| Storage | **full-size SD**, up to 2 TB, **no internal** (The Headphone List, Headfonia via search) | one UHS-II SD slot (Phile Web) | **full-size SD** UHS-II, up to 2 TB, **no internal** (GT2 manual; The Headphone List) | **full-size SD** UHS-II up to 2 TB (Phile Web); USB-A host port for USB drives; internal **Unknown** (none mentioned) |
| Size | 119×68.6×21 mm | same | portable | 180×180×63 mm, about 2.7 kg: a "luggable" |

Popularity: all are niche, very expensive players. Head-Fi has long
threads for the Gold Touch, GT2 ("Introducing Lotoo PAW GT2") and Mjolnir
("New top Lotoo Mjolnir", 27+ pages). Sales figures: **Unknown**. Note
the PAW 6000 uses microSD, while this whole group uses **full-size SD**.

## 2. Connecting to a Mac

- **Lotoo (GT2 manual p. 13):** on USB connect, choose Charging,
  **Storage** ("an external USB disk"), USB DAC (computer) or USB DAC
  (phone). So USB mass storage with a mode prompt, like the 6000. No MTP.
- **Lotoo (Mjolnir manual pp. 8, 24):** a USB-C port "for USB DAC/
  Storage", a separate USB-C PD port for charging only, and a USB-A host
  port for external drives. The computer sees a removable disk; eject
  before unplugging.
- **Users (The Headphone List, Mjolnir):** a mode is forced on connect
  and can't be changed until the cable is unplugged; a USB-C to USB-C
  cable is needed for Mac/Windows.
- **Gold Touch / Titanium:** USB-C (USB 3.1) for data and charging, also a
  USB DAC (The Headphone List 2019; Titanium manual p. 8). The Storage
  prompt is not described for these two, but they run the same OS, so the
  same prompt is likely. **Unknown.**
- **Users:** GT2 USB-C 3.1; Mjolnir card transfer about 300 MB/s.
- **USB vendor ID, product ID, USB strings, SCSI disk strings: Unknown**
  for every model. No usb.ids entry, lsusb dump or kernel quirk names
  Lotoo.
- **File system: Unknown.** Manuals only say a card in a wrong format is
  offered for formatting in the player (Titanium p. 13; Mjolnir p. 19).
  The Mjolnir and GT2 show a Format option under SD card info. The 5000
  MKII manual allowed FAT32 or exFAT; for 2 TB cards exFAT is implied.
- **Drives shown / volume name: Unknown.** Presumably one drive, the SD
  card, with the card's own label (no internal storage).
- **Wireless name:** the GT2 appears as "TOUCH2-XXXX" for AirPlay, DLNA
  and Bluetooth (GT2 manual pp. 16, 53–54); a hint, not a USB string.
- macOS quirks: none reported.

## 3. Folder layout

- **Lotoo (all four manuals):** firmware files go in **`UPGRADE/`** at the
  SD card root. QueueSync must never touch it.
- **Lotoo:** the file browser (folder icon) browses the card directly;
  unsupported files are hidden.
- Where the media database or user playlists are stored on the card:
  **Unknown.** Treat any unknown root folder or hidden file as the
  player's.
- No required music folder: music can go anywhere (folder browsing).
- Hidden `._*` / `.DS_Store` handling: **Unknown.**

## 4. Music

- **Lotoo (GT2, Titanium manuals; Mjolnir Phile Web):** DSD (DFF, DSF,
  ISO, DSD64–512), WAV, MP3, FLAC, APE, OGG, M4A, AAC. PCM up to 768 kHz.
  **ALAC and AIFF are not named** for any of the four (same gap as the
  6000). WavPack and APE art improved in Gold Touch firmware 1.1.1.4.
- **Users:** the GT2 reviewer says rare formats and special characters in
  file names are handled; ALAC not mentioned.
- Unsupported files are hidden from the browser (manuals).
- **Lotoo (2021, Phile Web via search):** an update let the Gold Touch
  (and 6000) read ID3 tags in WAV files.
- Tags read in M4A, sort tags, album artist, disc number, compilation:
  **Unknown.**
- **Browsing:** Playlist, Artist, Album, Song, Folder (The Headphone List
  on the Gold Touch). Folder view plays at once without waiting for the
  database. Lists can be filtered by quality tier (High/Standard/Normal)
  and by sample rate (Mjolnir review), sorted by quality or name
  (Titanium manual p. 10).
- **Library:** a database. After changing files on the card, "update the
  database" or playlists hit removed files (all manuals). Reinserting the
  card triggers a rescan (Titanium p. 29). Gold Touch 1.1.1.4 brought "a
  new database system" that recognises far more files (Phile Web 2019).
  Users call the GT2 scan quick on a large card. Rescan after a USB
  disconnect: **Unknown.** Library size limit: **Unknown.**
- **Gapless:** added on the Gold Touch in 1.1.1.4 (Phile Web 2019);
  "flawless" on the GT2 (The Headphone List); listed for the Mjolnir
  (Phile Web).
- Some CUE files parse into extensionless tracks (Mjolnir p. 18,
  Titanium p. 13).
- Path or name length limits, unshowable characters: **Unknown.**
  Japanese text input added in 1.1.1.4, so CJK displays.

## 5. Playlists

- **Lotoo (manuals):** on-device editable lists "My Favorite", "Recent",
  "All Songs", plus user lists built by swiping songs or folders. Deleting
  a list doesn't delete files. Where these are saved: **Unknown.**
- **M3U: no source found for any of the four.** None of the touch-family
  manuals mention M3U. The Gold Touch 1.1.1.4 notes (2019) list no M3U
  change; that year's M3U fix (UTF-8, `.m3u`, relative paths) was for the
  PAW 5000 / 5000 MKII / Gold 2 only. For the 6000, `LOTOO_PAW.md` found
  only weak hints (a "`/` in m3u supported" note; one user says `.m3u`
  opens from Folders view but not the Playlists list).
- So: playlists **off** until a device check shows an `.m3u` loads.

## 6. Album art

- **Lotoo:** the playback screen shows the album cover by default
  (Titanium pp. 9, 17; Mjolnir p. 12). Albums view has a thumbnail mode
  (users).
- Embedded art works (6000 family, see `LOTOO_PAW.md`). APE art added in
  Gold Touch 1.1.1.4.
- `folder.jpg` / `cover.jpg`: **Unknown.**
- Size: one Head-Fi user (via search, in the 6000 note) says 1200×1200
  embedded art is fine on the Gold Touch. Screen is 800×480, so 500–800 px
  would be plenty. Progressive JPEG: **Unknown.**

## 7. Audiobooks

- No audiobook mode, chapters, speed or per-file resume in any manual.
  `.m4b` not listed. **Off.**

## 8. Podcasts

- None. **Off.**

## 9. Video

- None. The manuals cover audio only. **Off.**

## 10. Photos

- None. **Off.**

## 11. Other

- **Lyrics (Lotoo, GT2 manual pp. 18, 20; Mjolnir p. 12):** swipe left on
  the playback screen for lyrics; "Show Lyrics" setting, on by default.
  Whether from `.lrc` files or embedded tags: **Unknown.** Titanium manual
  has a "lyrics" heading, text cut off.
- E-books/text: none.
- Play counts/ratings written to a file: **Unknown**; "Recent" list exists
  but storage unknown.
- **Wireless:** Gold Touch: Wi-Fi only for firmware updates, Bluetooth
  (The Headphone List 2019). GT2: Bluetooth SBC/AAC/LDAC in and out,
  Wi-Fi AirPlay and DLNA receiver, LTTP (Lotoo's own lossless link, WT-1
  transmitter). Mjolnir: Bluetooth in/out, AirPlay, Roon Ready (Phile
  Web; Roon was greyed out at review time), LTTP. No streaming apps on any.

## 12. Firmware

- **Gold Touch:** 1.1.1.0 (units at 1.1.0.27 or earlier must step through
  it), **1.1.1.4** (2019-08-02: new database, gapless, random, Japanese
  input, APE art, WavPack/AAC fixes; Phile Web). A post-1.1.1.9 version is
  mentioned on Head-Fi (via search). 2021: ID3 in WAV; MQA decoding
  planned. Latest version and date: **Unknown.**
- **Titanium:** its own firmware line, not the Gold Touch's (re-check
  2026-12-14, mp3tidalwave repost of 2025-08-26). Latest seen there:
  Gold Touch 1.1.2.19, Titanium 1.3.1.11, GT2 1.6.1.5, Mjolnir 1.4.0.10
  (repost dates; the builds look older).
- **GT2:** "LTOS 1.6" per The Headphone List (2026-05 review). Exact
  version list: **Unknown.**
- **Mjolnir:** 1.4.0.6 at review (2024-09), then LTTP beta (The Headphone
  List). Updates over Wi-Fi as well as by card.
- **How to update (all four manuals):** battery over 20%; copy the
  package's files to `UPGRADE/` at the SD root; *Settings → Software
  version* → detect and confirm; player powers off when done. Updates
  don't delete files.
- **Read the version:** *Settings → Software version* (also hardware,
  wireless version and serial number on Mjolnir).
- Custom firmware: none known.

## 13. What this means for QueueSync

- **One definition family with the PAW 6000:** same OS, same Storage
  prompt, same database and playlist UI. Gold Touch, Titanium and GT2
  could share one "Lotoo touch (SD)" definition; the 6000 differs only in
  using microSD. Mjolnir fits too, though it's a 2.7 kg luggable.
- **Connect steps:** "On the player, choose Storage." Say the mode can't
  be changed until unplugged.
- **Recognition:** no USB IDs known. Until a device check, recognise by
  card layout only: an `UPGRADE/` folder is a weak hint (shared by all
  Lotoo players). A card reader is an option for full-size SD.
- **Content kinds:** music **on**; playlists **off** (no M3U evidence);
  audiobooks, podcasts, video, photos **off**.
- **Formats:** safe set MP3, AAC (.m4a), WAV. ALAC and AIFF unconfirmed:
  convert to AAC or WAV until checked.
- **Art:** embedded art; size 500–800 px. Add `cover.jpg` only if it's
  confirmed read.
- **Never touch:** `UPGRADE/` and any folder/file QueueSync didn't write.
- **After sync:** tell the user to update the database (or reinsert the
  card) so removed songs don't break the on-device lists.

## 14. Device checklist

1. USB vendor:product ID, manufacturer/product/serial strings and SCSI
   disk vendor/product in Storage mode (each model).
2. Card file system the player formats to (FAT32 or exFAT), partition
   scheme, and the volume name it shows.
3. Does a `.m3u` / `.m3u8` load (UTF-8, relative paths, `/`)? Where does
   it show (Playlists list or Folders only)?
4. ALAC `.m4a` and AIFF playback.
5. `folder.jpg` / `cover.jpg` read? Embedded art size limit?
6. Does the database update after USB disconnect, or only on manual
   update / card reinsert?
7. Where the database, user playlists and "Recent" list live on the card.
8. Do `._*` files show as tracks or break the scan?
9. Lyrics from `.lrc` beside the song, or embedded only?
10. Gold Touch: is the Storage prompt the same as the GT2's?
11. Latest firmware version for Gold Touch, GT2, Mjolnir; is the Gold
    Touch still sold?
12. Mjolnir: any internal storage? Does the USB-A host drive show in the
    same library?

## 15. Sources

https://www.manualslib.com/manual/3788459/Lotoo-Paw-Gt2.html
https://www.manualslib.com/manual/2334015/Lotoo-Paw-Gold-Touch-Titanium.html
https://www.manualslib.com/manual/3377148/Lotoo-Mjolnir.html
https://www.phileweb.com/news/d-av/201908/02/48104.html
https://www.phileweb.com/sp/news/d-av/202011/20/51595.html
https://www.phileweb.com/news/d-av/202401/17/59649.html
https://www.phileweb.com/sp/news/d-av/202412/13/61734.html
https://www.phileweb.com/sp/news/d-av/202412/13/61735.html
https://www.phileweb.com/sp/news/d-av/202101/26/51993.html
https://www.phileweb.com/sp/news/d-av/201809/20/45105.html
https://theheadphonelist.com/lotoo-paw-gold-touch-the-hand-of-midas/2/
https://theheadphonelist.com/lotoo-paw-gt2-the-gold-standard-levels-up/
https://theheadphonelist.com/lotoo-paw-gt2-the-gold-standard-levels-up/2/
https://theheadphonelist.com/lotoo-mjolnir-thunderstruck-a-dap-review/2/
https://www.headfonia.com/review-lotoo-paw-gold-touch/2
https://www.headfonia.com/review-lotoo-paw-gold-touch/3/
https://www.headfonia.com/lotoo-paw-gold-touch-2-review/
https://headfonics.com/2019/02/lotoo-paw-gold-touch-review/
https://www.fidelity-magazine.com/?p=16145
https://www.muzix.eu/mt/spd/LTO-MJOLNIR/LOTOO-MJOLNIR-Player-audio-digital-portabil-si-de
https://www.e-earphone.jp/collections/70/products/423970
https://www.head-fi.org/threads/lotoo-paw-gold-touch-touchscreen-4-4mm-bal-usb-dac-bluetooth.875802/
https://www.head-fi.org/threads/introducing-lotoo-paw-gt2.974691/
https://www.head-fi.org/threads/new-top-lotoo-mjolnir.964478/
