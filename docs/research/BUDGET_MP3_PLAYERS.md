# Generic budget MP3 players (AiMoonsa, AGPTEK, Ruizu, Mymahdi): research notes

Checked 2026-12-05. For "Budget MP3 players (AiMoonsa B27, AGPTEK, Ruizu)" (#77). No one on the project has
any of these, so every fact here is 🔶 until a device check. All are
button or touch players with their makers' own firmware, not Android.
Question: can one generic "budget MP3 player" definition cover them?
Built (#77): the `budget-mp3-actions` family base, under the AiMoonsa
B27, AGPTEK M3 and Ruizu X02; see "The family base" below.

## Strongest sources

- "More ATJ21XX stuff", Tom Tildavaan, 2026-03-08 (read via a feed
  mirror; the original, https://infosec.press/tildavaan/more-atj21xx-stuff,
  returned a bot check): https://lotide.fbxl.net/collection_targets/1524/items/9811
- AGPTEK A02 user guide with FAQ (ManualsLib 1068089, pages 10, 12, 14,
  15, 19 read): https://www.manualslib.com/manual/1068089/Agptek-A02.html
- AGPTEK A02(S) manual (ManualsLib 2642011):
  https://www.manualslib.com/manual/2642011/Agptek-A02.html
- AGPTEK M3/M13 manual (ManualsLib 1636889; an older 8 GB M3):
  https://www.manualslib.com/manual/1636889/Agptek-M3.html
- AGPTEK A65 manual (ManualsLib 3669165, excerpts only):
  https://www.manualslib.com/manual/3669165/Agptek-A65.html
- Ruizu X02 manual (ManualsLib 1484361):
  https://www.manualslib.com/manual/1484361/Ruizu-X02.html
- Ruizu X02 review, audioreviews.org, 2018-08-29:
  https://www.audioreviews.org/ruizu-x02-8-gb-the-budget-sonic-pocket-knife/
- AiMoonsa B27 manual (ManualsLib 3507921, excerpts only):
  https://www.manualslib.com/manual/3507921/Aimoonsa-B27.html
- AiMoonsa B27 manual copies on manuals.plus, quoted only in search
  summaries (pages 403): https://manuals.plus/asin/B0CLG9PZKG
- Review counts: nullfake (B27, 2026-03-29):
  https://nullfake.com/amazon/gb/B09Q8QJXH5 ; SoundGuys (AGPTEK M3 64 GB):
  https://www.soundguys.com/product/agptek-m3-64gb-mp3-player-with-bluetooth/

## Popularity

#72's bar is written for third-party firmware; for players the same
idea ("widely used") is applied here through Amazon review counts and
rank. No Amazon page was read directly (all blocked); figures come from
mirrors and change often.

- **AiMoonsa B27:** 10,788 Amazon reviews, 4.33 stars (nullfake,
  2026-03-29); desertcart mirrors show 8,542 to 9,790 reviews and "#1 in
  MP3 & MP4 Players" (search summary). Clearly passes.
- **AGPTEK M3 (64 GB, Bluetooth):** 2,018 reviews, 4.2 stars, "#4 in MP3
  & MP4 Players" (desertcart mirror, search summary). Passes.
- **AGPTEK A65X:** Walmart 32 GB listing has 109 ratings (search
  summary). Amazon count not found. Unknown.
- **AGPTEK A02X:** no count found. The A02 line is old (manuals from
  2016 on) and widely listed. Unknown.
- **Ruizu X02:** "#82 in MP3 & MP4 Players" (desertcart.nz mirror,
  search summary); count not found. On the market since at least 2015
  (Head-Fi thread 744865). Probably passes; unconfirmed.
- **Ruizu X55:** no count found. Unknown.
- **Mymahdi** (M230 and others): no count found. Unknown.

## Table

"–" = no source found. All 🔶.

| | AiMoonsa B27 | AGPTEK A65X / A65 | AGPTEK M3 | AGPTEK A02X / A02 | Ruizu X02 | Ruizu X55 | Mymahdi M230 |
|---|---|---|---|---|---|---|---|
| Chip | – ("DSP chip", listing) | – (Actions likely, see below) | – (plays AMV) | – (Actions tool, see below) | Actions ATJ212X (Tildavaan) | – | – |
| OS | own firmware | own | own | own | uC/OS-II-based SDK (Tildavaan, general) | own | own |
| Built-in memory | – ; ships with a 64 or 128 GB TF card and card reader (listings) | 64 GB (A65 64 GB listing) | 64 GB (SoundGuys); 8 GB on old M3 (manual p. 9) | 8/16 GB (A02 manual p. 23, 45) | 8 GB most listings; "4GB/8GB/16GB" in one manual copy | 64 GB (listing title) | – |
| Card / max | TF; 256 GB (ownlisto review) | – | TF, 128 GB (SoundGuys) | TF, 128 GB (A02 p. 8) | TF, 128 GB (manual p. 25) | – | TF, 128 GB (M230 manual summary) |
| Bluetooth | 5.2, music only (manual p. 30) | 5.3, headphones/speakers only (A65 manual p. 11) | 5.3 (SoundGuys) | – (A02XT has it) | no | 5.3, headphones/speakers only (listing) | 5.0 or 5.2 (listings) |
| USB mode | "removable disk (or portable device)" (manuals.plus copy) | – | "Charge & Transfer" → removable disk (manuals.plus copy) | removable disk (A02 p. 10) | "Charge & Transfer" (p. 6); "like any external hard drive" (review) | – | – |
| MSC or MTP | MSC likely; "portable device" wording leaves MTP open | – | MSC | MSC | MSC | – | – |
| Drive name | – | – | – | – | – | – | – |
| File system | – | – | – | exFAT: "Format ... with exFAT option" (A02 p. 10) | – | – | – |
| Formats | MP3, WMA, APE, FLAC, WAV, ACELP; "not M4A" (manual p. 7) | MP3, WMA, APE, FLAC, WAV, DRM, ACELP (A65 64 GB manual) | MP3, WMA, OGG, APE, FLAC, WAV, AAC-LC, ACELP; AMV video (manual p. 9, 48) | MP3, WMA, APE, WAV, FLAC; record MP3/WAV/ACT (p. 8, 15) | MP3, WAV, APE, WMA, FLAC; record ACT; AMV video (p. 25) | MP3, WMA, APE, FLAC, WAV, DRM, ACELP, OGG (listing) | – |
| M3U | – | – | – (3 on-device playlists) | not said; Media Go playlists suggested (p. 14) | – (3 on-device playlists, p. 17) | – | – |
| Audiobook | no mode; bookmarks for TXT only (manual copy) | bookmarks, speed (Walmart A65X review) | bookmarks (p. 45) | "Add Bookmark For Your Audio Book" (p. 14); speed −8..+8 (2642011 p. 5) | music bookmarks in settings (p. 16) | – | – |
| Order | – | – | – | by name, ASCII, "not by #" (p. 15) | "All songs ... in alphabet order" (p. 14) | – | – |
| Library refresh | "Update Playlist" in Music or Settings | "Update Playlist" (A65 troubleshooting) | "Update Playlist" (FAQ) | "playlist refresh" (p. 41) | – | – | – |

## Shared firmware families

**Verdict: one definition for an "Actions ATJ budget player" family
looks likely for AGPTEK and Ruizu, and probably AiMoonsa; Mymahdi is
unknown and should stay out until a source names its chip.**

Evidence for AGPTEK + Ruizu as one family:

- "We have confirmed that RUIZU and AGPTEK are the same company"
  (Tildavaan). The ARM ADFUS.BIN is "in the ATJ2157 firmware packages
  from RUIZU, AGPTEK, and others"; ATJ215X is "now used in almost all
  'budget' devices".
- Actions-only formats show up across both: ACT recording (X02, A02),
  AMV video (X02, old M3), ACELP (M3, A65), and "DRM" in the lists
  (A65, X55).
- AGPTEK firmware is flashed with Actions' "Audio Product Tool" (A02S/
  A02X/A02PL update guide, manuals.plus summary; a Head-Fi AGPTEK user
  whose unit only that tool could see, search summary).
- Same menus: "Charge & Transfer" on connect, three on-device playlists,
  "Update Playlist", Local folder / Card folder split, bookmarks.

AiMoonsa B27: no chip named. It lists ACELP and uses the same "Update
Playlist" wording, which fits the family, but that is a hint, not proof.

No JieLi or Rockchip source was found for any of these models. Other
names in the wider market (WOLFANG, YOTON) "seem built by the same
company" (Tildavaan), not checked here.

What one definition would hold (all 🔶): USB storage, card plus maybe
internal memory (two drives: the #19 case), MP3/WMA/FLAC/WAV safe set,
no AAC/ALAC (B27 "not M4A"), no M3U, files ordered by name so
zero-padded names, one folder per album, audiobooks as
author/book/chapter folders (A02 p. 19), library refresh needed on the
player. Differences to allow: Bluetooth or not, card included vs.
internal memory, screen size.

## Sample rate and bit depth (checked 2026-12-09, for #165)

Read on ManualsLib for "Per-player encoder limits in the player
definition" (#165). All 🔶.

| | Highest sample rate | Highest bit depth | Source |
|---|---|---|---|
| AGPTEK A02 | **48 kHz**, every format ("8KHz---48KHz"); the page says files play "only within the ranges listed below" | not stated | manual 1068089 p. 18 ("Can I Play Flac, Or Other Music Formats") |
| AGPTEK M3/M13 | not stated | not stated; its top rate, 1536 kbps (probably WAV), is exactly 16-bit 48 kHz stereo | manual 1636889 p. 9 (English), p. 48 (Japanese) |
| Ruizu X02 | not stated | not stated | manual 1484361 p. 25 |
| AiMoonsa B27 | not stated | not stated ("not M4A" only) | manual 3507921 p. 7; pages 8–12 not read |
| AGPTEK A65 | spec page not found | not found | manual 3669165 (pp. 1–3 read); also 1986307 and 4120026, not read |

The A02's page 18 also gives bit rates: MP3 5–384 kbps, MP2 8–320 kbps,
probably WMA 32–448 kbps, PCM/WAV 128–1536 kbps (again 16-bit 48 kHz at
most), AAC-LC 8–320 kbps, ACELP 5–64 kbps at 8–16 kHz. The extracted text
is jumbled, so which range is which format is partly inferred.

So: one stated limit (48 kHz on the A02) and one strong hint (16-bit 48
kHz on the M3). For the family definition, `maximumSampleRate: 48000` is
sourced for the A02; `maximumBitDepth: 16` is an inference from the PCM
bit rates on both manuals, and must be marked so until a device check
(a 24-bit FLAC played or refused).

## Manuals re-read (2026-12-09, for #77)

Read on ManualsLib to fill the gaps the definitions need. All 🔶.

- **Album art:** none of the three manuals mentions it (B27 pp. 1, 7–9;
  M3 pp. 4–6, 8, 9; X02 pp. 6, 7, 10–16, 20, 23). The M3 and X02 have a
  picture viewer (JPG/BMP/GIF on the M3), not cover art in Now Playing.
- **Connecting:** the X02 asks "Charge & Transfer" or "Charge & Play"
  (p. 6) and shows "as flash driver" (p. 23). The M3's English pages give
  no steps; the B27's readable pages mention only its card reader (p. 7).
  No drive names or counts.
- **Built-in memory and card:** the M3 (p. 5, 8/16 GB built in) and the
  X02 (p. 10) have **Local folder** and **Card folder**. The B27 ships
  with a card and a card reader; its built-in memory isn't stated.
- **Library update:** Music → **Update Playlist** on the M3 (p. 5) and
  the B27 (p. 8, menu list); Music → **Update Card Data** on the X02
  (p. 14).
- **Audiobooks:** no audiobook mode on any. Bookmarks by hand (M3 p. 6,
  X02 p. 13); the X02 "can not continue your play after turn off" (p. 23).
- **Order:** "alphabetical sequence" (B27 p. 8), "alphabet order" (X02
  p. 14); the M3 doesn't say.
- **File system:** not stated in these three.
- Not read: B27 pages 2–6 and 10–13 (no text served), M3 pages 2, 3, 7,
  X02 pages 2–5, 8, 9, 17–19, 21, 22, 24, 25, and the 49-page X02
  manual (ManualsLib 1607051).

## The family base

`PlayerDefinitions/bases/budget-mp3-actions.json` holds only what the
three share by the evidence above: music in `Music` as MP3, FLAC and WAV
(every manual lists them; WMA, APE and OGG aren't formats Apple's apps
give), no covers, no playlists, no audiobooks or podcasts, the card only
(FAT or exFAT), Charge & Transfer, Music → Update Playlist. Each player's
file gives its name, firmware name, sources and formats note; the X02's
also its Update Card Data step.

Why each choice:

- **Formats:** the M3 lists AAC-LC, but no source says in `.m4a` files,
  and the B27 says "not M4A", so AAC stays off everywhere. Songs from
  Apple Music become MP3 256 kbps (`AudioEncoders.firstChoice`).
- **No audio limits:** 48 kHz is stated only for the A02, not on this
  base; 16-bit is inferred. The base rule (a fact goes in the base only
  with the platform's documentation or reports from two players) keeps
  both out. A device check or an owner's report fills them in.
- **Card only:** the M3 and X02 show two drives (built-in and card) and
  their USB IDs are unknown, so, as on the Snowsky players, QueueSync
  uses the card.
- **Photos ❓:** the M3 and X02 view pictures, but their screen sizes
  aren't known.

**Weighing evidence:** an owner's report with proof (what the Mac showed,
logs, a photo of the screen) on the player list's GitHub page outweighs
these manuals. It changes that player's file; the base only when two
players agree.

## Open questions for a device check

1. USB vendor:product ID and SCSI strings; do all share an Actions ID?
   Drive names on a Mac; one or two drives with a card in?
2. MSC or MTP on the B27 ("portable device")? On newer A65X/X55?
3. FAT32 or exFAT on stock; does a macOS-formatted exFAT card work?
4. Order: file name (ASCII) or tag track number; folder order by name
   or by write order (as on the Mechen M30)?
5. Is there a fixed Music, Record or Audiobooks folder, or any folder?
6. Does any model read `.m3u` (Media Go hint on the A02)?
7. Resume: per file position for audiobooks, or last track only?
8. Do `._*` files show as tracks or break "Update Playlist"?
9. Mymahdi M230: chip, USB mode, formats.
10. Does a 24-bit or a 96 kHz FLAC play, play wrongly, or get skipped?

## Not read

Amazon pages and Q&A (not reached); manuals.plus, manuals.online,
manualshive, manualsfile, desertcart, Newegg, Walmart (403 or bot
checks); Head-Fi Ruizu X02 thread (bot check); iFixit A02 teardown
(chip names only in an image); AGPTEK support downloads and the Audio
Product Tool; no A65X, A02X or X55 manual found by that exact name.
