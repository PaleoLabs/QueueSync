# Swim and sport players with built-in storage: research for their player definitions

Researched 2026-12-05; re-checked and defined 2026-12-14 (see the end).
Issue: #140.

Labels: **Shokz** (maker's own site, guides, FAQ), **Nank**, **H2O**,
**Sony** (maker pages), **Users** (reviews, forums), **Unknown** (nothing
found; goes on the checklist at the end).

Common to all of these: no screen, no browse by tags, no playlist files.
Play order and folder handling are the whole game. Web search did not turn
up USB IDs for any of them (nobody posted lsusb/system_profiler dumps that
the search engine found), so every USB ID below is **Unknown**.

---

## 1. Shokz OpenSwim Pro (top pick)

### The player in one paragraph
Bone-conduction open-ear headphones with Bluetooth plus an MP3 mode.
**Shokz:** 32 GB of built-in storage, about 8,000 songs by Shokz's estimate;
about 6 hours of MP3 playback on one charge (another Shokz guide says up to
9 hours). Announced January 2024, global release June 2024 (Users: press
releases). Chip and firmware platform: **Unknown**. **Still sold** (Shokz's
current product pages). Price: **Users:** about $179.95 / GBP 169 at launch
(Tom's Guide). Very popular: it is the usual first recommendation in
swim-headphone reviews (TechRadar, Tom's Guide, Men's Fitness, ultrarunning.com).
Its predecessor, the **OpenSwim** (formerly Xtrainerz), has no Bluetooth,
is MP3 only and is a separate older model (see 1b).

### Connecting to a Mac
- **Shokz:** use the included magnetic USB cable only. The headphones show
  up as a drive named **SWIM PRO** in Finder. Drag files on, then eject.
  No transfer software; the Shokz app does not move music.
- **Shokz:** if it doesn't mount, reconnect the cable and check Finder's
  setting for showing external disks.
- **Shokz:** do not format it with Disk Utility; delete files on the drive
  instead. Don't unplug mid-transfer (it can damage files or storage).
- **Users (Apple Community):** some drags fail, with a red badge on the
  file, especially protected/purchased AAC files from Music (protected
  files are not playable anyway).
- **Unknown:** USB vendor/product IDs, USB strings, SCSI vendor/product,
  file system (probably FAT32 or exFAT; not stated), partition layout.
  Drives showing: one (volume "SWIM PRO").
- **Shokz (for the older OpenSwim):** when plugged in, the headphones
  need a moment to "organize files" afterwards (LED flashes red and blue,
  buttons dead). Likely similar on the Pro: **Unknown**.

### Folder layout
- **Shokz:** folders are allowed and useful (warm-up, intervals,
  podcasts). After the relevant firmware update, holding Volume + or
  Volume - about 2 seconds in MP3 mode skips between folders.
- **Users (a French review):** a firmware update let it take MP3 folders
  directly and let you switch playlists from the buttons.
- **Unknown:** folder depth limit, hidden or system files, any database
  file the player makes.

### Music
- **Shokz:** MP3, FLAC, WAV, AAC, M4A, APE, WMA. So MP3, AAC and WAV from
  Apple's apps play; **ALAC is not listed** (an `.m4a` ALAC file may fail:
  **Unknown**). AIFF not listed.
- **Users (Apple Community):** Apple-purchased AAC files cause trouble,
  mostly from DRM or odd files. Shokz says if a file won't play, convert
  it to MP3.
- **Play order (matters most):** **Shokz** says playback "may not follow
  the file names" you see on the computer; numeric prefixes like 01, 02
  help you read the order but may not set it. **Users (one review):** songs
  play top to bottom in the order they were *uploaded*, or shuffled.
  **Shokz (older OpenSwim FAQ):** files are sorted by when each transfer
  *finished*. So: treat it as **write order**. That points to copying
  files one at a time, in the wanted order, never in parallel.
  **Unknown** on the Pro, so test (checklist).
- **Shokz:** the Shokz app (5.6.0 or later) can pick the order, sequential
  or shuffle, and switch "playlists". Buttons: hold Multifunction + Volume +
  for 2 seconds to change order. What "playlists" means (probably folders):
  **Unknown**.
- **Unknown:** tags read, gapless, bit-rate limits, name-length limits.

### Playlists
- **Shokz:** no playlist files documented. The app's "playlist" switching
  seems to map to folders or app-side lists. No `.m3u`: treat as **none**.

### Album art, video, photos, lyrics
- No screen. All **n/a**; leave off.

### Audiobooks and podcasts
- **Shokz (older OpenSwim FAQ):** audiobooks are transferred like music.
  No resume-position or chapter feature documented for the Pro: **Unknown**.
  `.m4b` not listed as a format (it is AAC in an MP4 container; may or may
  not play). No podcast mode; Shokz suggests a "podcasts" folder.

### Firmware
- **Shokz:** updates come through the Shokz app. No public version list
  found. Version readable in the app (assumed): **Unknown**.
- Custom firmware: none known.

### 1b. OpenSwim (original, formerly Xtrainerz)
- **Shokz FAQ:** no Bluetooth. Shows as an "OpenSwim (Formerly Xtrainerz)"
  hard drive through the USB charging cradle. Formats: MP3, WMA, FLAC, WAV
  (Linear PCM only), AAC 16 to 320 kbps. Drag songs, audiobooks or folders on.
  Order: by when each transfer finished. "Play Current Folder" plays one
  folder; "Play All Folder" plays everything. Mac: emptied files may still
  play or show as using space until deleted again from the Trash.
- Storage: 4 GB (**Users**, memory; not on the FAQ page: verify). Likely
  discontinued or being replaced by the Pro: **Unknown**.

---

## 2. Nank (Naenka) Runner Diver2 Pro

- **Nank / Users:** bone-conduction headphones, IP69, Bluetooth 5.4
  (some listings say 5.3), **32 GB** built-in MP3 storage, about 10 hours
  battery. Triple tap switches to MP3 mode. Released 2025 (**Users**,
  press: AndroidGuys, TechRadar review). Still sold. Price: **Unknown**
  (roughly mid-$100s in press; not checked). Popularity: smaller than
  Shokz but TechRadar rates it among the best waterproof headphones, and
  there is a Head-Fi showcase page.
- **Users (Head-Fi):** MP3 mode offers sequential or random play.
  Underwater, only the on-board (TF/MP3) mode works.
- **Unknown:** everything else: USB IDs, how it mounts, file system,
  formats (the listing says "more formats" without naming them), order rule,
  folders, playlists, audiobooks. The Naenka Runner Pro 2 is a sibling.

## 3. H2O Audio Tri 2 Pro and Sonar 2 Pro

- **Users (reviews):** Tri 2 Pro: bone conduction, IPX8, Bluetooth 5.3,
  **8 GB** storage, about 9 hours battery. Sonar 2 Pro: sources disagree on
  storage (TechRadar says 8 GB, Active.com says 32 GB). Tri 2 Pro also
  sold as a multisport model. In production: yes (current H2O pages and
  Best Buy listing). Price and sales: **Unknown**; reviewed by TechRadar,
  Tom's Guide, GearJunkie.
- **Users (GearJunkie, Sonar 2 Pro):** music goes on through H2O's
  **PLAYLIST+ app**, uploading songs, podcasts and audiobooks by hand; the
  reviewer hoped for drag-and-drop later. So these **may not mount as a
  drive on a Mac at all**. Same for the Tri 2 Pro: **Unknown**. If the
  headphones are app-only, QueueSync can't support them.
- **Unknown:** everything else (USB IDs, formats, folders, order).

## 4. Sony NW-WS623 / NW-WS625 (Walkman W series)

- **Sony:** 4 GB (WS623) / 16 GB (WS625) neckband player with Bluetooth,
  IPX5/IPX8, released 2017. **Discontinued** (Sony Japan says no longer
  sold at its store; retailers show it out of stock or marked
  discontinued; some third-party stock around $118 to $148).
- **Sony (help guide):** plays MP3 (32 to 320 kbps, 32/44.1/48 kHz), WMA,
  FLAC (16-bit), WAV (44.1 kHz PCM), AAC in `.mp4/.m4a/.3gp`
  (16 to 320 kbps). Copy-protected files do not play. ALAC and AIFF not
  listed. Older Sony Walkmans use Sony's mass-storage layout with a
  `MUSIC` folder (**Unknown** for this model; check). Not worth a
  definition unless users ask.

---

## What this means for QueueSync
- Treat these as **"folder of audio files, order set by write order"**
  players: music on; playlists, art, video, photos, lyrics off.
- The Shokz order rule (write order vs. file name) is the key unknown. If it
  is write order, the writer must copy files one by one, sequentially, in
  album/track order, and rewrite changed folders in full to keep order.
- Folders likely work as "playlists" (one folder per playlist or album) on
  Shokz: model as folder-per-playlist with no playlist files.
- Apple Music AAC `.m4a` is fine on OpenSwim Pro (AAC listed); ALAC should be
  transcoded or skipped until checked.
- Recognition: no USB IDs found. Likely by volume name ("SWIM PRO") plus a
  USB vendor lookup once someone reads them.
- OpenSwim Pro and OpenSwim (old) could share a definition with different
  format lists. Nank Diver2 Pro and H2O are not usable until checked.

## Device checklist
1. Shokz OpenSwim Pro: `system_profiler SPUSBDataType` and
   `diskutil info`: vendor/product IDs, strings, file system, partition map,
   volume name.
2. Order test: copy 01 to 05 out of order and by name; also two folders;
   see playback order. Test whether sorting is by name, write order, or
   directory order.
3. ALAC `.m4a`, `.m4b`, AIFF: do they play?
4. Does it make a hidden database, `.Trashes` or other files? Max folders,
   max depth, max file count?
5. Does deleting or rewriting a file reorder others?
6. Same checks for the Nank Diver2 Pro: does it mount as a drive?
7. H2O Tri 2 Pro / Sonar 2 Pro: does it mount as a drive, or app only?
8. Firmware version and what changed with folder skipping.

## Sources
https://shokz.com/blogs/guides/guides-for-openswim-pro
https://shokz.com/blogs/news/openswim-pro-mp3-storage
https://shokz.com/pages/openswimpro-support
https://uk.shokz.com/pages/openswim-faq
https://tomsguide.com/wellness/fitness/shokz-openswim-pro-review
https://techradar.com/health-fitness/fitness-headphones/shokz-openswim-pro-review
https://ultrarunning.com/featured/review-shokz-open-swim-pro-headphones/
https://mensfitness.co.uk/review/shokz-openswim-pro/
https://discussions.apple.com/thread/254320119
https://discussions-jp-prz.apple.com/thread/254925964
https://www.techradar.com/health-fitness/fitness-headphones/nank-runner-diver2-pro-review
https://www.head-fi.org/showcase/nank-naenka-runner-diver2-professional-swimming-headphones.26835/
https://androidguys.com/news/get-to-know-nank-runner-diver2-pro/
https://www.tomsguide.com/wellness/fitness/h2o-audio-tri-2-pro-review
https://gearjunkie.com/health-fitness/h2o-audio-sonar-2-pro-review
https://www.roadtrailrun.com/2024/11/h2o-audio-tri-2-tri-2-pro-reviews.html
https://h2oaudio.com/collections/mp3-players/products/sonar-pro-underwater-headphones-with-mp3-bt
https://helpguide.sony.net/dmp/nwws620/v1/en/contents/TP0001272131.html
https://www.sony.jp/walkman/products/NW-WS620_series/index.html

## Re-check and definition (2026-12-14)

Re-checked against Shokz's OpenSwim Pro (S710) manual (Japanese PDF on
Shokz's CDN, opened; the English user guide site didn't answer), Shokz's
storage guide, OpenSwim Pro guide and product page (opened), H2O's Sonar 2
Pro page (opened) and resellers (snippets). Corrections to the notes above:

- **Formats.** The Pro's manual gives limits: MP3, WMA, AAC, M4A and APE
  up to 48 kHz and 16-bit; FLAC and WAV up to 96 kHz and 24-bit; WMA
  Lossless, Pro and Voice not supported; APE Fast and Normal only. ALAC,
  AIFF and `.m4b` are named nowhere (the M4A bit-rate ceiling, 291 kbps,
  suggests ALAC wouldn't qualify: an inference).
- **Audiobooks.** The Pro's own manual names audiobooks in its copying
  step, and Shokz's storage guide suggests a folder for "audiobooks and
  podcasts". No place kept per file is described.
- **Podcasts.** Only that storage-guide folder suggestion; no podcast mode.
- **Playlists.** The Pro's FAQ: playlists switch in the Shokz app (5.6.0
  or later) or with the buttons. What a playlist is isn't said.
- **Order.** Shokz: "playback order may not follow the filename order";
  numbering "may not determine playback order by itself". The rule itself
  isn't stated for the Pro.
- **Original OpenSwim:** Shokz's US store marks it sold out and
  discontinued; 4 GB confirmed. Left out.
- **H2O Sonar 2 Pro:** H2O's page says "drag & drop" from a Mac or PC,
  `.m4a` and MP3, 8 GB, music, podcasts and audiobooks; it may mount after
  all. Not defined here: drive name, folders and order are unknown.
- **Nank Diver2 Pro:** still nothing on how it mounts. Left out.
- **FINIS Duo:** resellers only; MP3 and WMA, 4 GB, magnetic dock. Niche;
  left out.
- **Not found:** the Pro's file system, USB IDs, folder depth, resume,
  playlist files, system files.

The definition, 🔶 and chosen by hand (no USB IDs): one Built-in drive
known by `SWIM PRO`, FAT32 or exFAT; MP3, AAC, FLAC and WAV in `Music`, at
most 24-bit and 96 kHz; audiobooks in `Audiobooks` and podcasts in
`Podcasts` (on because Shokz's own manual and guide mention them, a
maintainer decision); no covers or photos (no screen); playlists ❓. Play
order isn't recorded: docs/PLAYERS.md §15 item 8's field isn't built, and
the maintainer chose to leave it until a device check.
