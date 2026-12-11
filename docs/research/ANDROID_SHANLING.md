# Shanling Android players: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Builds on ANDROID_GENERAL.md; only Shanling-specific facts are here.

Labels: **Shanling** (maker's site), **Users** (forums, reviews, retailers, press), **Unknown** (nothing found; goes on the checklist). Search coverage was thin. Head-Fi pages mostly came back only as search summaries. No Shanling manual for the music app was found, and most playlist facts come from other Shanling models.

## 0. Correction to the player list

- **The M5 Ultra is not Android.** **Shanling** positions it as running its own "MTouch" system, made to avoid Android's complications. **Users:** it is Linux-based and cannot sideload APKs. It has a microSD slot (**Users**: up to 2 TB). It needs its own note, like the M1 Plus (also MTouch). Treat it as a sibling of the Q2-style players, not an Android card.
- **Shanling Android models found:** M3 Ultra (2022), M6 Ultra (2022), M7 (2022), M8T (2025), M3 Plus (2025, newer than the list given). Older: M3X, M6 Pro 21, M8, M9 Plus (all **Users** mentions; not researched).

## 1. Shared facts

### The player app and scanning
- **Shanling:** the stock app is the "Shanling Music" app. **Unknown:** whether its current name is "Eddict Player". The Eddict App Store listing (iOS) says it scans any chosen folder, including TF/microSD cards (**Users**, App Store text). Nothing ties it to Shanling's Android app.
- **Shanling (M6 setup page):** run "Library Update" in the app; it reads tags and builds album, artist and genre lists. You can skip it by browsing **Folders**, which is useful when swapping cards often.
- **Users:** with ready-made playlists on a card, folder view shows everything; album and artist views may split the tracks.
- **Unknown:** scan speed, whether a card inserted triggers a scan on its own, whether the app uses MediaStore or its own scan, and file name or path limits.

### USB: is mass storage offered?
- **Shanling (M6 setup page, original M6):** a USB MODE switch in Quick Settings chooses Disk (Storage) or USB DAC. The same page says that for storage you pull down the notification and pick file transfer, then internal memory and the card show up as "MTP USB Device". So the "Disk" mode is MTP in practice.
- **Shanling (M6 V3.0 notes):** no Mac drivers needed (original M6; **Unknown** for the Ultra).
- **Users:** one M6 Ultra owner on firmware 1.22 said USB disk mode did not work for them at all (Windows). Another asked how to mount an M6 Ultra on a Mac; the answer was DAC mode, which is not file access. M8 owners say Android File Transfer broke after a firmware update; OpenMTP was suggested.
- **Result:** no sign of true mass storage on any Shanling Android model. **Unknown** for sure. A card reader is the route.

### Playlists
- **Users (M3X, Android):** put the `.m3u` in the app's own folder in internal memory (`shanlingApp/Playlist`), then use the Import icon in the app's Playlists screen.
- **Users (M6 21):** build the playlist elsewhere, export a **relative-path** `.m3u` to the card, create a new playlist in the app, and open the file from its folder.
- **Users (M1 Plus, MTouch, not Android):** the `.m3u` must be in `_explaylist_data` at the card root, with paths like `A:\...` from the card root. Do not assume this for Android models.
- **Shanling (M0 firmware notes, MTouch):** relative paths resolve from the playlist's own folder; absolute paths start at the device root.
- **Users (M2s):** relative paths on the SD card were not found by that player (MTouch era).
- **Unknown:** for the Android models: whether import is automatic, whether the app scans for playlists, `.m3u8`, BOM, CRLF, case, `#EXTM3U`, limits, where the app saves its own playlists.

### Art, audiobooks, podcasts, video, photos, other
- **Users (M1 Plus, MTouch):** some ALAC and DSD files did not show embedded art. Missing art gets a built-in placeholder. **Unknown** for Android models.
- **Unknown:** folder art file names, art size limits, `.m4b` and chapters, resume, speed, podcasts, video and photo support in the stock apps. Because the models are open Android, any of Android's own Gallery/Video apps or third-party apps can be installed; the ANDROID_GENERAL rules (`Movies/`, `Pictures/`, `Audiobooks/`) apply.
- **Shanling (M8T article):** open system for third-party music and streaming apps; the Play Store is preinstalled (**Users**, KeepHiFi).
- **Shanling (M6 setup):** an APK install needs a microSD card present (internal memory cannot be used for it). This is for the original M6; **Unknown** for others.
- **Shanling (M6U):** hi-res up to 32-bit/768 kHz, DSD512 and MQA 16x. M8T: **Users** disagree on DSD (512 vs 1024).

### Firmware
- **Users:** the M6 Ultra got a firmware update adding Roon and Roon Arc support. M8T moved to Android 13; early units had a charging issue (KeepHiFi). Version numbers, dates and how to update: **Unknown** (not looked up per model).
- Custom firmware: none found.

## 2. M3 Ultra
- **Shanling / Users:** Snapdragon 665, Android 10, 3 GB RAM, 32 GB internal, **one microSD slot** (up to 2 TB per PhileWeb). Released Dec 2022. Price: about 70,000 yen street estimate (press), US price **Unknown**.
- In production: **Unknown**. Popularity: reviewed by HeadFonics, 6moons; active Head-Fi thread.
- USB IDs: **Unknown**.

## 3. M6 Ultra
- **Shanling:** Android 10, Snapdragon 665, 4 GB RAM, 64 GB internal, one microSD slot (max **Unknown** on the maker page). Four AKM AK4493SEQ DACs. MSRP 919 USD / EUR. Early August release (2022, per press dates; the page gives no year).
- In production: **Unknown**. Popular: large Head-Fi thread (50+ pages).
- USB IDs: **Unknown**.

## 4. M7
- **Users / press:** Snapdragon 665, Android 10 at launch, 6 GB RAM, 128 GB internal, one microSD slot up to 2 TB. ES9038PRO DAC. Release around June 2022. Price about 1249 USD pre-order (a retailer), 160,000 yen (press estimate).
- In production: **Unknown**. USB IDs: **Unknown**.

## 5. M8T
- **Shanling:** Android 13, tube output (two JAN6418), shipping 2025. **Users:** Snapdragon 665, 6 GB RAM, 128 GB internal, one microSD slot up to 2 TB (TechRadar, HomeTech Review), dual AK4499EX; about 1499 USD. USB DAC via XMOS XU316 (so the port also does DAC input).
- In production: yes, as far as reviews through Feb 2026 show; not confirmed from the maker. USB IDs: **Unknown**.

## 6. M3 Plus (not on the list; current)
- **Users:** Android 13, Snapdragon 665, 4 GB RAM, 64 GB internal, one microSD slot up to 2 TB. Sold from May to June 2025, 469 USD at launch (499 USD per a later review). In production: probably; **Unknown** officially.

## 7. USB IDs (all models)
- Nothing found for the Android models. Android shows MTP over USB anyway, so they would not appear as disks on a Mac.
- Unrelated hit: Windows driver entries list Shanling USB audio IDs `VID_0EA0 PID_6002` and `VID_20B1 PID_3020` (**Users**, Driver Fusion page). These are for DAC chips in Shanling's USB audio, not tied to a model. Do not use them for recognition. `0x2972` is FiiO's, not Shanling's.

## 8. Card behaviour
- **Shanling (M6 setup):** the card and internal memory appear together when connected. Nothing found on the file system or partition table the players create, the volume label, or whether they reformat unknown cards. **Unknown.**
- Android 10 models (M3 Ultra, M6 Ultra, M7) have no `Recordings/` folder; Android 13 models (M8T, M3 Plus) do (per ANDROID_GENERAL).

## 9. What this means for QueueSync
- Treat all as "Android card" base definition. Music under `Music/`; no `.nomedia`. Folder view works even if the library is not updated, so tell owners to run "Library Update" or browse by folder.
- Playlists: write relative `.m3u`, UTF-8, forward slashes, in a `Playlists` folder, and tell owners to import from the app (M3X and M6 21 reports). Do not use `_explaylist_data` or `A:\` paths for Android models.
- Tell owners the card reader is needed: no mass-storage mode was found.
- M5 Ultra and M1 Plus are MTouch, not Android; put them in a separate definition. M5 Ultra card sync might work via a USB disk mode (**Unknown**).
- Siblings: M3 Ultra, M6 Ultra, M7 on Android 10 can share one definition; M8T and M3 Plus on Android 13 share another.

## 10. Device checklist
- [ ] Is the stock app Shanling Music or Eddict Player on each model, and what version?
- [ ] Does any model offer true USB mass storage on a Mac?
- [ ] Where does the app read playlists on the card, and how is a relative `.m3u` handled? `.m3u8`, BOM, CRLF, case.
- [ ] Does it auto-scan after a card insert; how long for a big card?
- [ ] Art file names and size; does ALAC/M4A art show?
- [ ] `.m4b` as an audiobook; resume.
- [ ] Do `._*` and `.DS_Store` files show up as tracks?
- [ ] Which file system and partition table the player makes on a new card; volume label.
- [ ] Production status per model.
- [ ] Firmware versions and how to update.
- [ ] USB IDs (run `system_profiler SPUSBDataType` on a Mac).
- [ ] Video and photo support and folders.

## 11. Sources
https://en.shanling.com/article-IntroM6U.html
https://en.shanling.com/article-M6Setup.html
https://en.shanling.com/article-IntroM8T.html
https://en.shanling.com/article-IntroM3U.html
https://en.shanling.com/article-IntroM5Ultra.html
https://en.shanling.com/article-M6-V3_0.html
https://www.head-fi.org/threads/shanling-m3x-portable-player-our-smallest-android-player.950199/page-25
https://www.head-fi.org/threads/shanling-m1-plus-new-generation-of-compact-mtouch-players.973682/page-8
https://www.head-fi.org/threads/shanling-m6-player-new-version-with-ess-dacs-coming-soon.913871/post-16485875
https://www.head-fi.org/threads/shanling-m0-smallest-hi-res-portable-player-new-firmware-v3-6.874859/post-14317861
https://www.head-fi.org/threads/shanling-m6-ultra-4x-akm-ak4493s-dac-snapdragon-665-android-10-dap.963936/page-21
https://www.head-fi.org/threads/shanling-m8-android-portable-player.939962/post-17035625
https://www.phileweb.com/news/d-av/202212/09/57066.html
https://www.head-fi.org/threads/introducing-shanling-m7-portable-hi-fi-android-player.962946
https://www.head-fi.org/threads/shanling-m5-ultra-high-end-mtouch-portable-player.972100/post-18026099
https://headfonics.com/shanling-m8t-review/
https://techradar.com/audio/portable-media-players/this-portable-hi-res-audio-music-player-has-a-tube-amp-and-android-for-a-serious-mix-of-the-retro-and-modern
https://www.notebookcheck.net/Shanling-M3-Plus-promises-Hi-Fi-sound-thanks-to-quad-DAC-and-800mW-at-mid-range-price.1010634.0.html
https://apps.apple.com/app/id1529232239
https://treexy.com/products/driver-fusion/database/sound-video-and-game-controllers/shanling/usb-audio/

## 12. Re-check, 2026-12-10 (before writing the definition)

Shanling's own pages opened: M6 setup guide, M3X, M3 Ultra, M3 Plus, M6 Pro,
M6 Ultra, M8T and M9 Plus, the M3 Ultra V1.10 notes, the Eddict page, and the
M3 Plus quick start guide (PDF, read in full).

- **App name:** Shanling Music. **Eddict Player is the phone app** that
  controls it over Bluetooth (SyncLink), which answers §1 and §10.
- **Scan:** "Library Update", the app's first menu item; Folders works
  without it (M6 and M6 Pro). A 6moons review says the same of the M3 Ultra.
- **The M3 Plus guide** covers the card (one slot, up to 2 TB) and nothing
  about the app: no playlists, formats, covers or scanning.
- **Formats:** no page names file types, only PCM, DSD and MQA limits. The
  review played AIFF and FLAC. Apple Lossless appears only in a reseller's
  listing, so it's left out: those songs count as unplayable.
- **Playlists:** nothing from Shanling. The M6 and M3X owners' reports (§1)
  are still the only evidence, and their pages didn't open. Written
  relative, at the top of the card, so no path needs `..`.
- **Not found:** auto-scan, short-song filters, folder-art names, card file
  systems, `.m4b`, resume. Shanling's M7 page is gone (404), and the M8T page
  doesn't mention its card slot.
- **More Android models:** M6, M6 Pro (Android 7.1), M8, M9, M9 Plus (Android
  10). The M7T was seen only in a listing, so it isn't named.
