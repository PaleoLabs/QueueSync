# Android music players in general: research for their player definitions

Researched 2026-12-05. For "Android players: guide owners to sync through a card reader" (#69). Background for #17. This is the base that every Android player maker note builds on.

Each answer is labelled:

- **Android docs** — developer.android.com and source.android.com.
- **Source code** — AOSP MediaProvider (`FileUtils.java`, `ModernMediaScanner.java`, read from android.googlesource.com, 2026-12-05). Only part of `ModernMediaScanner.java` was readable (the first 100,000 of 118,692 characters).
- **Maker** — the app maker's own site or forum staff.
- **Users** — forum posts, issue trackers, reviews.
- **Unknown** — nothing found; goes on the checklist.

Search coverage was thin for the third-party apps. Poweramp's forum blocked fetching (HTTP 403), and Neutron's and Musicolet's pages gave nothing. Treat the app sections as leads, not facts.

## 1. The platform in one paragraph

Android is the operating system on many audiophile players (Shanling M-series, FiiO, HiBy "Android" models, iBasso, Cayin, Sony NW-A and others; see each maker note). They run a stock-like Android with the maker's music app, and users often add Poweramp, Neutron, UAPP, foobar2000 mobile or Musicolet. The music library is **not** a file on the card. It is the Android MediaStore database, kept in the player's internal storage and rebuilt by scanning. So QueueSync only has to put files in the right folders on the card. Android finds them on its own. Versions in the field run from Android 7 to 14 or later (per maker note).

## 2. Why the card reader is needed (#17, #69)

- **Unknown (not read here):** the text of issues #17 and #69 was not available to this run; the brief only names them.
- **Android docs:** MTP lives outside the MediaProvider module since Android 11 (MediaProvider is the part that indexes media). That fits what users see: Android devices offer MTP (or PTP) over USB, not a drive.
- So a Mac sees no volume when the player is plugged in. Mac needs a third-party MTP tool; QueueSync does not do MTP. The microSD card in a reader appears as a normal drive.
- Some Android players also offer a USB mass-storage or "disk mode" switch. That is **per maker note**.

## 3. How Android indexes removable storage

### What gets scanned
- **Android docs:** MediaProvider indexes each storage volume that the system reports with a MediaStore volume name. A microSD in a slot counts. Transient volumes (USB OTG drives) are discouraged by the docs. A maker can mark a volume as indexable.
- **Android docs:** on a newly mounted volume MediaProvider creates these top-level folders: Music, Podcasts, Ringtones, Alarms, Notifications, Pictures, Movies, Download, DCIM, Documents, Audiobooks, Recordings. `Recordings` appears only from Android 12 (the docs say "not created on 11 and lower"). From Android 12 a maker can skip creating some of them.
- **Android docs:** Android 10 added content-type detection from file extension and tag/metadata extraction for audio, video and images. Android 11 added columns like `is_favorite` and `is_trashed`, and the Recordings folder. Android 12 and later let the maker tweak the default-folder list.
- **Users:** a scan can be triggered by inserting the card, by a reboot, or by a media-scan request from a file manager or app. Speed varies a lot per player (per maker note).

### .nomedia and hidden folders
- **Source code (`FileUtils.java`):** a folder whose name starts with a dot is hidden from media scanning. A folder holding a `.nomedia` file is also hidden. Hidden means everything below it is skipped.
- **Source code:** exceptions. The card root, `Android/data`, `Android/obb`, and the **top-level default folders** (Music, Podcasts and so on) are always scanned; any `.nomedia` there is ignored (the code removes it). `DCIM/Camera` and Screenshots folders are also always visible. A `.nomedia` in any other folder, such as `Music/Artist`, **does** hide that subtree.
- **Source code (`ModernMediaScanner.java`):** the `.nomedia` file itself is never indexed. Files under a hidden folder are marked hidden.
- **Users:** a stray `.nomedia` is the usual reason a folder is missing in UAPP and similar apps. The fix is to delete it on the Mac.
- **For QueueSync:** never write dot-folders or `.nomedia` into content folders. macOS adds `._*` AppleDouble files and `.DS_Store`, `.Spotlight-V100`, `.fseventsd`, `.Trashes` on cards. Those are dot-names, so Android's own scan skips dot-folders. But many third-party apps that walk folders themselves may list `._song.mp3` files as broken tracks (**Unknown**, check on a device). Writing with `COPYFILE_DISABLE`-style no-metadata copies avoids them.

### Folder decides the type flags
- **Source code (`FileUtils.java`):** audio type is worked out from the lower-cased path: segments like `/music/`, `/podcasts/`, `/audiobooks/` (and the others in the default list) select the class. Matching is **case-insensitive**. Files that match none default to music.
- **Android docs:** `IS_MUSIC`, `IS_PODCAST` and `IS_AUDIOBOOK` are separate non-zero flags (`IS_AUDIOBOOK` added in API 29, Android 10; `IS_PODCAST` since API 8).
- So the practical rule is: songs under `Music/`, podcasts under `Podcasts/`, books under `Audiobooks/`. `Audiobooks/` does not exist as a flag source before Android 10 (**Unknown** whether Android 9 treats it as music; assume yes).
- **Unknown:** whether an `.m4b` outside `Audiobooks/` is flagged by file type. Not seen in the readable code.
- Ringtones/, Alarms/, Notifications/ set `IS_RINGTONE`/`IS_ALARM`/`IS_NOTIFICATION`; keep songs out of them or they vanish from music apps. `Recordings/` sets `IS_RECORDING` (Android 12+).

### Other media
- **Android docs:** `Movies/` and `DCIM/` and `Pictures/` feed the Video and Images collections (Gallery / Photos app). `Pictures/` and `DCIM/` are both indexed as images. Video files anywhere under a non-hidden folder are indexed as video; the standard place is `Movies/`.
- **Unknown:** per-player gallery/video apps, formats and limits (per maker note).
- Android 13 split media permissions into audio, images and video for apps. This changes what an app may read, not what the scan indexes.

### Case and names
- FAT32 and exFAT keep case but compare case-insensitively on a Mac and on Android's sdcardfs/FUSE layer for the standard folders (per **Source code** above, the default-folder match ignores case). Anything below those folders: **Unknown**, but avoid names differing only by case.

## 4. Card file systems

- **Android docs:** a card can be used as **portable** storage (stays FAT32 or exFAT; a card reader can open it) or **adopted** (merged into internal storage).
- **Android docs:** adopted storage is encrypted with dm-crypt, formatted ext4 or f2fs, and the keys stay on the phone. It cannot be mounted elsewhere. A Mac can't read it at all, so QueueSync must tell the owner to use the card as portable storage (which needs a reformat; data loss).
- **Android docs / Users:** FAT32 for cards up to 32 GB and exFAT above 32 GB are the usual factory formats. Many players accept both. NTFS support varies (per maker note).
- exFAT is the right choice for Macs and big cards. FAT32 has the 4 GB file limit (long DSD or video files).
- **Unknown:** partition layout on cards formatted by each Android player (MBR with one partition is typical on phones; some players make GPT or no partition table, like the HiBy R1).

## 5. Telltales that a card belongs to an Android player

No USB IDs exist in a card reader, so QueueSync must guess from what is on the card. Possible signs:

- **`Android/`** at the root: created by Android (app data under `Android/data/<package>`, `Android/obb`, and `Android/media`). It strongly suggests the card was used in an Android device. **Source code:** MediaProvider treats `Android/data` and `Android/obb` as special.
- **`LOST.DIR/`**: made by Android's volume check (fsck-style) and used for recovered file fragments. **Users:** appears on cards that were pulled out mid-write or had a file system error; it can reappear after a reboot. Not on every card, so it is a weak sign. Never delete from it without the user's say-so.
- The standard folder set (`Music`, `Podcasts`, `Ringtones`, `Alarms`, `Notifications`, `Pictures`, `Movies`, `Download`, `DCIM`, `Documents`, `Audiobooks`, `Recordings`) all present together. **Android docs:** MediaProvider makes these on a new volume. Seeing most of them at once is a good sign; seeing only `Music` is not.
- `.android_secure` and `.thumbnails` (older Android versions): **Unknown**, seen in old guides only. Hidden `.Trash-*` or `.Trashes`: not Android.
- Volume label: often the maker's name or the card's own label; **Unknown** in general.
- **Per maker note:** maker folders (e.g. a "Playlists" folder, a maker `.db` file).
- **For QueueSync:** recognise "Android" by `Android/` plus at least two of the standard folders. Then offer the matching Android player list (per maker note), because the card does not say which model. Ask the owner.

## 6. Audio formats and tags on Android

- **Android docs / Source code:** Android's own decoder (stagefright/MediaCodec) handles MP3, AAC/M4A, FLAC, Vorbis, Opus, WAV and (since Android 10) ALAC is **not** universal in the platform decoder (**Unknown**: many DAP makers add their own). AIFF, DSD, APE, WV: per app or per maker note.
- Tag extraction on scan: ID3v1/v2, MP4 atoms, Vorbis comments, giving title, artist, album, album artist, track, disc, year, genre, compilation flag. **Unknown** for sort tags: Android's `MediaStore` has no sort columns for audio beyond `TITLE_RESOURCE_URI`; apps differ.
- Apple Music files carry AAC/ALAC in `.m4a`. Whether `.m4a` ALAC plays is per maker and app. The big third-party apps (Poweramp, Neutron, UAPP, foobar2000) bring their own decoders (**Maker** claims, not re-verified here).

## 7. Playlists

### What the platform does
- **Android docs:** the MediaStore playlist API (`MediaStore.Audio.Playlists`) was **deprecated in API 31 (Android 12)**; Google points to **M3U files** as the replacement.
- **Source code (`ModernMediaScanner.java`):** playlist files are stored as their own media type, named from the file name, and their entries are resolved in a **separate pass** after files are scanned. The format list (.m3u / .pls / .wpl) was in the unread part, so it is **Unknown** here. The pass is skipped for the internal volume.
- **Users:** apps that rely on MediaStore see `.m3u` files on an SD card but often show **0 entries** (VLC for Android on Android 11, an Asus Android 10 report). Cause not confirmed: probably the path style.
- So the platform cannot be relied on to import playlists. Each app's own rules matter (below).

### Path style (general)
- **Users (Auxio, Symfonium, BlackPlayer threads):** Android apps that write m3u use absolute paths like `/storage/emulated/0/...` or `/storage/XXXX-XXXX/...`. The card's volume name (`XXXX-XXXX`) is the card's serial and changes per card. Some apps (BlackPlayer) don't support relative paths. Many import failures come from absolute-vs-relative mismatch.
- **Best bet for a card moved between devices:** **relative** paths from the playlist's folder, forward slashes, UTF-8. Whether each player accepts that is per maker note and per app.
- Case sensitivity: the card is FAT/exFAT but Android's path layer may compare case-sensitively in some apps. **Unknown**; match the exact case of the real file name.
- Encoding: UTF-8 is the safe choice. BOM and line endings: **Unknown** in general.
- `.m3u8` vs `.m3u`: **Users:** a Hi-Fi Cast post says Android seemed to ignore `.m3u8`, so `.m3u` is safer for some apps. Per app.

## 8. Album art

- **Android docs:** Android 10 and later builds thumbnails itself and keeps them in the MediaStore (the old `AlbumArt` thumbs database is gone). Apps read embedded art from the file or look for a picture in the album's folder.
- Common folder file names apps accept: `cover.jpg`, `folder.jpg`, `front.jpg`, `AlbumArt.jpg`, `albumart*.jpg` (older Windows Media style). **Unknown** which are accepted in the system itself; per app.
- **Users / foobar2000 changelog:** foobar2000 mobile reads embedded art and folder images, including WebP (`folder.webp`).
- QueueSync's `cover.jpg` is the safe general choice. Embedded art is the safest of all (it travels with the file). Size limits: per maker note (large progressive JPEGs can be slow or skipped; **Unknown**).

## 9. The common third-party apps

### Poweramp (Android; Maker's forum, 2026)
- **Maker (forum staff, via search summaries):** Poweramp reads relative-path m3u files but **writes absolute paths** when it saves. It seems to match by ignoring non-matching leading folders, and by the last folder plus file name (**Users**, not official).
- **Users:** a playlist placed in the music folders showed 0 songs, while the same file loaded fine through Poweramp's **Import external m3u** command. So import it by hand; do not rely on the scan.
- **Unknown:** the folder Poweramp scans for playlists on its own, `.m3u8` and BOM handling, and where it writes its own playlists. Poweramp stores its own playlists in its database (internal), not on the card (**Unknown**, to check).
- **Maker (forum):** audiobook resume works per folder: *List Options → List Position* remembers the current track in a folder; *Per Track Progress* (Settings → Library) remembers the position inside a long file. **Users:** playing the same book from Albums can overwrite the position saved from Folders; v3 testers reported per-track progress lost after a restart. A `.m4b` was reported as not recognised in one rescan.
- **Scan:** library scan uses chosen folders (including the card) and MediaStore data (**Unknown** in detail). Album art: **Unknown** here (embedded and folder images are known to work in general).
- Progress / resume data is internal, not a file on the card: **Unknown**.

### Neutron Music Player
- Search found nothing usable. **Unknown:** playlists (formats, folder), scan, art, audiobook resume. Neutron is known to play DSD and many formats (**Users**, not verified here). Check on a device.

### USB Audio Player PRO (UAPP)
- **Maker (developer posts on Head-Fi, 2015; older):** UAPP wrote m3u for local folders but could only read m3u placed in its own `UAPP/Playlists` folder. **Users (2023):** copy the m3u into `UAPP/Playlists`, restart, and accept the offer to convert it. Another note says external m3u needs **absolute** paths and URL encoding. All three are old or anecdotal.
- **Users:** the Folders view may fail to show a card folder while the Library view works. A hidden `.nomedia` can hide a folder. UAPP is slower than Poweramp at updating the library.
- **Unknown:** art file names, audiobook resume. **Users:** UAPP shows artwork less well than Neutron for streams (2018, minor).

### foobar2000 mobile (Android)
- **Maker (changelog):** since a 2.x release it needs the **All Files Access** permission to read the SD card; folder access through extensions was later restored. A library scan of a card folder runs in the Media Library settings and shows progress. It can take long (170 GB reported by a user).
- **Maker (changelog):** reads embedded art and folder art; WebP art (embedded and `folder.webp`) added.
- **Users:** playlists: m3u read-only use is reported; re-scan after copying files; no official statement on SD-card m3u. Its own playlists are stored in its app data, not easy to find (**Users**).
- **Unknown:** audiobook resume.

### Musicolet
- **Users (one Symfonium thread):** Musicolet can import and export playlist files; its exported file would not import in Symfonium. Nothing else found.
- **Unknown:** folders, relative paths, art, audiobook resume, how it scans. Musicolet is known as an offline-only app with folder browsing (**Users**, from general reputation; not verified here).

## 10. Video and photos

- **Android docs:** videos in `Movies/` (or anywhere not hidden) are indexed as video; photos in `DCIM/` and `Pictures/` as images. The Gallery/Photos app shows them. A card used in a phone camera puts photos in `DCIM/Camera`.
- Players: many audiophile Android DAPs have a video app and gallery; support is per maker note. **Unknown** here: codecs, limits, subtitles.
- QueueSync: video goes to `Movies/`, photos to `Pictures/` (or `DCIM/`) as a safe general default. Avoid `.nomedia` there. Photo and video support is **per maker note**.

## 11. Other facts

- Lyrics: embedded lyrics or `.lrc` beside the song, per app. **Unknown** in general.
- Play counts: stored in app databases internally (Poweramp, foobar2000), not on the card. QueueSync can't read them back from a card. **Unknown** for Musicolet and UAPP.
- Wi-Fi, Bluetooth, streaming: always present (per maker note).

## 12. Versions that matter

| Android | Notes |
|---|---|
| 9 (Pie) | Old scanner; `Audiobooks/` and `IS_AUDIOBOOK` do not exist; SD card scan via the older MediaScanner. |
| 10 | Scoped storage; `IS_AUDIOBOOK` (API 29); new scanner; MIME from extension. |
| 11 | `Recordings` not yet created; MediaStore indexing improvements; MTP outside MediaProvider. |
| 12 | `Recordings/` folder; MediaStore playlist API deprecated (API 31). |
| 13–15 | Split media permissions for apps (13); per-maker folder tweaks possible. Anything else: **Unknown**. |

## 13. What this means for QueueSync

- One shared "Android card" base: music under `Music/`, podcasts under `Podcasts/`, books under `Audiobooks/` (Android 10+). Makers can override via the definition.
- Never create `.nomedia` or write into `Ringtones/`, `Alarms/`, `Notifications/`.
- Don't touch `Android/`, `LOST.DIR/`, `.thumbnails`, and any folder the maker or app uses (per maker note).
- Playlists: platform import is unreliable. Use **relative `.m3u`**, forward slashes, UTF-8, in a folder the app scans (per maker note); fall back to a manual "import" step per app (Poweramp, UAPP).
- Art: embedded plus `cover.jpg`. Size per maker note.
- Recognition: no USB IDs. Use `Android/` plus several standard folders, then ask the owner which player.
- Warn owners: adopted cards can't be read; reformat as portable (exFAT) and keep a backup.
- Tell owners why a card reader is needed: Android shows MTP over USB, not a drive.
- Sibling players: all Android DAPs can share a base definition with per-maker overrides.

## 14. Device checklist

- [ ] Does the maker's music app read `.m3u` from the card? Which folder, relative or absolute, `.m3u8`, BOM, CRLF?
- [ ] Do dot-files (`._*`, `.DS_Store`) show up as bad tracks in the maker's app or in Poweramp?
- [ ] Is `.m4b` in `Audiobooks/` flagged as an audiobook (Android 10+)? On Android 9?
- [ ] Do ALAC `.m4a` files from Apple Music play in the maker's app?
- [ ] Is a `.nomedia` ever auto-created by the maker's software?
- [ ] Card file system and partition table the player makes (MBR, GPT, none).
- [ ] Which Android version, and does it create `Recordings/`?
- [ ] Poweramp, Neutron, UAPP, Musicolet: playlist folders, art file names, audiobook resume (all still open).
- [ ] How long a scan takes for a large card; does a rescan after unmounting happen by itself?
- [ ] What `Android/` and `LOST.DIR/` hold on a card from that player.
- [ ] Case sensitivity of paths in m3u on Android (card is exFAT).
- [ ] Whether video and photo apps (per maker) use `Movies/`, `DCIM/`, `Pictures/`.

## 15. Sources

https://source.android.com/docs/core/media/media-provider
https://source.android.com/docs/core/storage/adoptable
https://developer.android.com/reference/android/provider/MediaStore.Audio.AudioColumns
https://developer.android.com/reference/android/provider/MediaStore.Audio.Playlists
https://developer.android.com/training/data-storage/shared/media
https://android.googlesource.com/platform/packages/providers/MediaProvider/+/refs/heads/main/src/com/android/providers/media/util/FileUtils.java
https://android.googlesource.com/platform/packages/providers/MediaProvider/+/refs/heads/main/src/com/android/providers/media/scan/ModernMediaScanner.java
https://commonsware.com/blog/2019/10/11/storage-situation-removable-storage.html
https://forum.powerampapp.com/topic/7220-are-relative-paths-supported-in-playlists/
https://forum.powerampapp.com/topic/27830-created-playlists-find-moved-music-files-automatically-relative-m3us
https://forum.powerampapp.com/topic/19968-list-positionper-track-progress-settings-folders-vs-albums/
https://forum.powerampapp.com/topic/10385-audio-book-files-m4b-not-found/
https://www.head-fi.org/threads/usb-audio-player-pro-uapp-24-and-32-bit-playback-ubiquitous-usb-audio-support-for-android.704065/
https://foobar2000.org/changelog-android
https://www.foobar2000.org/changelog-mobile-2.26-preview
https://support.symfonium.app/t/m3u-playlist-import-issue-no-playlist-content-to-import-media/3412
https://support.symfonium.app/t/unable-to-import-local-playlist/9632
https://www.github.com/OxygenCobalt/Auxio/issues/693
https://code.videolan.org/videolan/vlc-android/-/issues/2463
https://zentalk.asus.com/t5/zenfone-6/android-10-android-media-scanner-bugs-playlists-not-syncing-or/td-p/191910
https://github.com/skiphansen/volumio-plugins/blob/master/README.md
https://www.cleverfiles.com/howto/recover-lost-dir-files.html
https://appuals.com/what-is-lost-dir-folder-android/
