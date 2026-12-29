# Supporting Many Players: Design

**Status:** accepted 2026-11-30. Built so far: step 2 of §14, "Player
definitions and per-card player" (#4): the definition format and checker,
the Q2 as data (`Core/Players`), cards saving their player and firmware,
schema versions, migration, USB signatures, the eligibility split, and the
welcome page and setup sheet asking which player. Step 3, "Device limits
in the profile" (#5): §12 rows 2, 5, 6, 9, 12, 13, 14 (limits), 15 (the
fact only), 18 and 32 are data. Step 4, "Features follow capabilities,
not firmware checks" (#6): the content-kind registry (`ContentKind`), the
tab bar from the profile, optional playlists with `loading`, extensions
in place of firmware checks, and a guard test; §12 rows 7, 10 (loading
and the import settings), 21 (`FirmwareKind` is gone: `InstallableFirmware`), 22,
23 and 28 are done. Step 5, "Wording names the player, with a guard test"
(#7): app text takes the player's and firmware's names from the profile,
"your player" when none is known, the "needs a firmware" text and link are
in the definition, and `WordingTests` guards it; §12 rows 26, 27 and 30
are done, row 29 moved to #9. It guides every multi-player issue after it.

**Accepted 2026-12-01:** players with more than one drive (§7.1, #19).
Not built yet.

**Planned 2026-12-04:** the fetchable catalog (§16, #50). Hosting
decided (§16.10); all six steps of §16.9 done. Catalog 2, the first
published, went live 2026-12-04 and the app picked it up.

**Why this matters:** support for many players is what sets QueueSync apart
from Q2 Sync. Today the app knows one player, the Shanling Q2, and much of
the code takes it for granted. This design makes every player fact a piece
of data the app looks up, so adding a player, a feature or a kind of
connection means adding to the system rather than rewriting it. That
includes cases nobody has thought of yet.

---

## 1. Goals

**First release**
- Built-in players: Shanling Q2 (stock and Q2 Pod), then the HiBy R1
  (HiBy's own firmware and Sonix).
- **Any firmware QueueSync doesn't list** (a modified or community one):
  set up from the player's stock settings in the wizard (§8.1).
- **Custom players:** a wizard where the user describes their player
  (folders, screen size, playlist format, features) and QueueSync syncs
  to it like a built-in one.
- The Q2 page's tabs (Music, Audiobooks, Podcasts, Photos) and every
  setting, limit, warning and instruction follow the player.
- Players connect as a drive: a USB cable in storage mode, or the card
  in a card reader.

**Later, and not a surprise when they come**
- Video (Android phones, 5th to 7th generation iPods).
- iPods synced directly through Apple's on-iPod database.
- Android over USB (MTP). Until then, an Android card in a card reader is
  a custom (or built-in) drive player.
- Players that show up as more than one drive (internal storage plus a
  card). Design accepted in §7.1.
- Importing and exporting player definitions, so users can share them.

**Not goals**
- Writing tags inside song files. Players read the files as they are.
- Formatting or erasing cards. That stays in Disk Utility.

---

## 2. Words used here

| Word | Meaning |
|---|---|
| **Player** | A hardware model: Shanling Q2, HiBy R1, iPod Classic 7G, "My Android phone". |
| **Firmware** | The software a player runs. The Q2 has two: stock and Q2 Pod. Most players have one, plus community firmwares QueueSync doesn't list (§8.1). |
| **Player definition** | The saved description of one player and its firmwares. Built-in or custom. |
| **Profile** | One player plus one firmware, resolved into a single value the app reads. |
| **Feature** (capability) | Something a player can hold: music, playlists, audiobooks, podcasts, photos, video, album covers. |
| **Content kind** | QueueSync's code for one feature: its library source, Q2-page tab, browser, sync planner and card folder. |
| **Connection** (transport) | How QueueSync reaches the player's storage: a drive (now), the iPod database, MTP (later). |
| **Extension** | Behaviour only code can provide, for named built-in firmwares: firmware install, Q2 Pod data backup. |
| **Card** | A saved storage location QueueSync syncs to: one drive. |
| **Drive** (of a player) | One of a player's storage areas, with a role: Built-in or Card (§7.1). Most players have one. |

---

## 3. Principles

These rules are what keep the system extensible. Each later section
applies them.

1. **The app asks the profile, never the player.** Views and the sync
   engine read `profile.photos?.maximumPerAlbum`, never "is this a Q2?".
   A test fails if "Q2" or "Shanling" appears outside player definitions.
2. **Player facts are data.** A player definition is a plain, versioned,
   saveable value. Built-in players and custom players use the same
   format, the same checker and the same code paths. Nothing a built-in
   player can describe is out of reach for a custom one, except
   extensions (rule 6).
3. **Missing means unsupported.** Each feature is an optional block that
   carries its own limits. No `photos` block means no Photos tab, no
   photo settings and no photo warnings. A player can't have photos
   without a screen size, because the screen size lives in the block.
4. **Content kinds are modules.** Music, audiobooks, podcasts and photos
   each plug into one registry. The tab bar, the sync preview and the
   capacity bar are built from the registry and the profile. Video
   becomes a new module plus a new block, without touching the others.
5. **Deciding is separate from writing.** The planner decides what should
   be on the player. A connection writes it. Today there's one
   connection (drive). The iPod database and MTP later add more behind
   the same line.
6. **Code-only behaviour is a named extension.** Firmware install and
   Q2 Pod data backup need real code. A definition lists the extensions
   it uses by name. A custom player can't use any. A build without
   `FIRMWARE_INSTALL` has no firmware install extension at all.
7. **Unknown is cautious.** When a fact isn't known, the default is the
   safe choice: touch less, warn more. For example, a custom player's
   card-only music scan looks only inside its music folder.
8. **Saved files are forward-compatible.** Every saved format (player
   definitions, the card list, the card's manifest) has a schema version.
   Unknown fields are kept, not dropped. An older QueueSync refuses to
   write a file a newer one made, rather than lose what it can't read.
9. **Every fact says how we know it:** checked on a device, documented
   by the maker, reported by users, or a guess. This feeds the
   capability table in docs/COMPATIBILITY.md, and lets the app hedge a warning that's only a
   guess.
10. **Tests run for every player.** The sync engine's tests run against
    every built-in player plus sample custom players. A Q2 assumption
    left in the engine shows up as a failing test, not a user's bug
    report.
11. **We list a few firmwares; users describe the rest.** Community
    firmwares and their forks change faster than anyone can track. A
    built-in firmware has to earn its place (§8.1); any other starts
    from the player's stock settings in the wizard.

---

## 4. How the pieces fit

```
  Player definitions                       Saved cards (devices.json)
  ┌───────────────────────────┐            ┌──────────────────────────┐
  │ Built-in (in the app)     │            │ card ID (volume UUID)    │
  │   Shanling Q2             │◀── ID ─────│ player ID + firmware ID  │
  │   HiBy R1 …               │            │ selections, settings     │
  │ Custom (players.json)     │            │ extension state          │
  │   "My Android phone" …    │            └──────────────────────────┘
  └────────────┬──────────────┘
               │ resolve(player, firmware)
               ▼
        ┌─────────────┐     features ∩ content-kind registry
        │   Profile   │───────────────────────────────▶ tab bar, settings,
        └──────┬──────┘                                 warnings, help text
               │
   ┌───────────┴────────────┐
   ▼                        ▼
 Planner (what goes     Connection (how it's written)
 on the player)            • Drive          (now)
   per content kind        • iPod database  (later)
                           • MTP            (later)
```

---

## 5. The player definition

A sketch in Swift. Final names may change while it's built; the shape is
what matters. Everything is `Codable`, so built-in and custom
definitions are stored the same way.

```swift
struct PlayerDefinition: Codable, Identifiable {
    var schemaVersion: Int            // bumped when the format changes
    var id: PlayerID                  // "shanling.q2", "custom.<uuid>"
    var origin: Origin                // .builtIn, .custom
    var identity: PlayerIdentity      // names, maker, icon
    var connection: ConnectionKind    // .drive now; .ipodDatabase, .mtp later
    var recognition: Recognition      // USB signatures, connect steps
    var storage: StorageFacts         // file systems, mount path, name rules, free-space reserve
    var firmwares: [FirmwareDefinition]   // at least one
    var sources: [FactSource]         // where the facts came from (principle 9)
    var extra: [String: JSONValue]    // unknown fields kept for newer versions (principle 8)
}

struct FirmwareDefinition: Codable, Identifiable {
    var id: FirmwareID                // "stock", "q2pod"
    var name: String                  // "Shanling (stock)", "Q2 Pod"
    var howToTell: String?            // "Q2 Pod looks like an iPod; stock is Shanling's own look."
    var features: Features            // what this firmware can hold, with limits
    var instructions: Instructions    // menu paths and steps on the player
    var reservedItems: ReservedItemRules  // items QueueSync must never touch
    var extensions: Set<ExtensionID>  // code-only behaviour, built-in only
    var featureFacts: [String: FeatureFact]  // how each feature is known, for the table in COMPATIBILITY.md
}
```

**How each feature is known.** `sources` says what was read or checked for
the whole player; `featureFacts` says, per firmware and feature, which
kind of evidence backs it (`FeatureFact`: kind, short note, date, and an
optional `appNote` (with `appNoteDetail`, its hover tip): a sentence the app shows on that feature's tab of the
player's page, e.g. that playlists are untested there, #180; only
where the evidence for a feature that's on is very thin, such as one
owner, one review, one retailer or undocumented song paths, never
just because it's unchecked, #207), keyed
by `FeatureKey` (music, playlists, albumCovers, audiobooks, podcasts,
photos). It feeds the capability table in docs/COMPATIBILITY.md: on and checked on a
device ✅; on from documentation or user reports 🔶; off but a guess that
it might work ❓; off ❌. Most players will be defined from research, so
🔶 is the normal case for a new built-in player. The checker refuses a
guess as the evidence for a feature that's on. Custom players carry none.

**Why features belong to the firmware.** Firmware changes what a player
can do: Q2 Pod adds audiobooks, podcasts and photos to the same hardware.
Facts that never change with firmware (screen size, USB signature, file
systems) belong to the player, and features refer to them.

**Overrides instead of copies.** A firmware lists only what differs from
a shared base, so Q2 stock and Q2 Pod can't drift apart by accident.
`PlayerDefinition` can hold `baseFeatures`, and each firmware's
`features` patches it.

**Identity.** `PlayerIdentity` holds the full name ("Shanling Q2"), the
short name used in sentences and columns ("Q2"), the maker (the heading
in the player chooser; "Apple (Rockbox)" for every iPod, since Apple's
firmware isn't supported, #402), an SF Symbol, and optional `aliases`: other names people search for in the
player chooser ("iPod Video", "FiiO" for Snowsky), only for words the
names and maker don't already contain. A custom player's icon is picked
from a short list.

### 5.1 Features

Every block is optional (principle 3). The Q2 Pod values below are
today's figures, moved out of the code.

| Block | Holds | Q2 Pod today |
|---|---|---|
| `music` (required) | folder; folder layout (artist/album/track template); playable audio formats; highest sample rate and bit depth (optional, §5.1.2); file size limit | `Music`, `Artist/Album/01 Title.ext`, all five formats |
| `playlists` | folder (empty: at the top of the card, #163; the music folder's name: directly inside it, songs written from there, #180); file type (`m3u`, `m3u8`); path style (absolute player path, relative to the playlist, relative to card root (`absoluteDevicePath` with an empty mount point), drive letter); `usesBackslashes`; line ending; encoding and byte-order mark; `#EXTM3U`/`#EXTINF`; maximum count; name length; **how they load** (`loading`: `imported` by the user on the player, or `direct`, the default) | `_explaylist_data`, absolute `/mnt/mmc/…`, CRLF, UTF-8, 100, 63 bytes, imported |
| `albumCovers` | file name; maximum size; names the player reads as folder art (covers are always written as baseline JPEG); **where the player reads covers** (`style`: folder image, embedded, or both; §5.1.1) | `cover.jpg`, 1000 px, `cover`/`folder` `.jpg`/`.jpeg`/`.png`/`.webp` |
| `audiobooks` | folder; layout (folder per book); whether books resume; file size that won't play; length that may not (a warning) | `Audiobooks`, 2 GB, about 24 h |
| `podcasts` | folder; layout (folder per show); whether video episodes are allowed | `Podcasts`, audio only |
| `photos` | folder; layout (albums as folders, loose photos allowed); screen size; output size; per-album and album count limits (copies are always baseline JPEG, well under any player's file size and pixel limits) | `Photos`, 375×290 screen, 750×580 output, baseline JPEG, 500 per album, 200 albums, 6 MB, 4096 px |
| `video` (reserved) | folder; layout; screen size; video formats; size limits | none |

The audio and video format lists name **formats**, not file extensions:
`.m4a` can be AAC or ALAC. Apple Music, Apple Books and Podcasts only
ever give MP3, AAC, Apple Lossless (ALAC), WAV and AIFF (`AudioFormat`,
a struct so an unknown name still loads), with no sample-rate or
bit-depth limits. A music block without a list plays all five. The
list may also name **FLAC** (#129): never in an Apple library, but
QueueSync converts to it, so a player that plays FLAC lists it. A
definition naming it loads in older versions too; they just never
convert to it. Recognising audio files on the card is a
separate, fixed list (`AudioFiles.recognisedExtensions`).

What happens to a file the player can't play is decided in one place,
`AudioOutputChooser` (copy with a card extension, convert, or skip):
**skip and report** ("Can't play on {player}: ALAC") for songs,
audiobooks and podcast episodes alike, unless the Music tab's
**Convert songs the {player} can't play** box is ticked: then a song is
**converted to** a format the player plays and the Mac writes (AAC,
ALAC, FLAC or WAV; #14, #129). Until the user picks one the format is
the player's first choice: FLAC on a player that plays it but not ALAC
(lossless, with tags and a cover), else AAC 256 kbps
(`AudioEncoders.firstChoice`). **Convert higher bit rate songs** makes AAC copies of
lossless and high-bit-rate songs on a player that plays AAC (#118). Books
and episodes are never converted. A player that plays all five gets every file as it is,
unopened. Otherwise the extension tells the format; an `.m4a`, `.m4b` or
`.mp4` is opened (AudioToolbox, cached by file and date) only when the
player plays one of AAC and ALAC but not the other. A file whose format
can't be told is skipped and reported. Copies already on the card of a
format the player no longer plays are removed at the next sync (unlike
cloud-only songs, which are kept).

### 5.1.1 Embedded covers (#111)

Proposed 2026-12-07; built 2026-12-07 (M4A, MP3 and FLAC). Some players show only artwork stored
inside the song file and ignore a `cover.jpg` beside it. Today they get
no covers at all.

**Worth it?** Yes. The players that need it are popular: the Innioasis
Y1 and Y2 (built-in now; stock reads embedded art only), and the Sony
Walkmans (Sony's advice is embedded baseline JPEG). Also the Mechen M30
and the HiFi Walker H2's Now Playing, and probably Lotoo and Shanling's
M0 Pro / M1 Plus. The risk is low: only the copy on the card changes.

**One setting, the app picks the way.** The user only decides
**whether** to add covers: the device page's **Add covers** switch,
unchanged, shown when the definition has an `albumCovers` block. The
definition's `style` decides **how** (principle 3: the screen follows the
definition, never a check of which player it is):
- `folderImage` (the default, so every definition today is unchanged):
  `cover.jpg` beside the songs, as now.
- `embedded`: the cover goes inside each song's copy on the card. No
  `cover.jpg` is written.
- `both`: treated as `folderImage`. It's cheaper: one small file per
  album instead of a change to every song.

No player gets an "inside the files" choice of its own. For a player
that reads folder images, embedding only costs card space and slower
syncs: the per-song picture and "travels with the file" gains hardly
matter on a card QueueSync lays out one album per folder. A player that
shows folder images only in some places gets `embedded` in its
definition after research, still without a new setting.

**What gets embedded.**
- The same picture folder covers use: the album's artwork in Apple
  Music (often kept in Music's own database, not in the file), as a
  baseline JPEG no bigger than `maximumPixels`. The size comes from the
  definition, which research sets from the player's screen and how it
  shows covers (a small thumbnail player gets a small limit).
- Only songs whose file has **no artwork of its own**. A song with
  artwork inside is copied as it is: it already shows, and it stays the
  user's file. Artwork already inside a song is never shrunk or replaced,
  even if it's large (decided 2026-12-07): rewriting songs that already
  show a cover gains nothing.
- Library files are never changed. The picture is added to the copy, in
  the same temporary-file steps conversion uses.

**File types.**
| Type | How | State |
|---|---|---|
| M4A (AAC, ALAC) | `covr` atom | Mostly there: `AudioConverter` already writes artwork into the M4A files it makes; reused for plain copies |
| MP3 | ID3v2 `APIC` frame, a small writer of our own (`ID3Cover`; Apple's frameworks can't write MP3 tags). Only the tag is edited; no MP3 encoding, so no LAME licence | Built (step 3) |
| FLAC | `PICTURE` metadata block, a small writer of our own (`FLACTags`, which also writes the Vorbis comments Apple's encoder leaves out). Works on any FLAC file, not only QueueSync's own conversions, ready for music from a folder (#83) | Built (step 4, with #129) |
| WAV, AIFF | Not embedded (WAV carries no tags in QueueSync) | Synced without a cover, as now |

**Keeping copies up to date.** The manifest entry records a fingerprint
of the cover embedded in that copy (none for a plain copy). When the
album's artwork changes, or covers are turned off, the planner updates
those songs like a conversion change (`SyncPlanner.outputChanged`), and
the preview shows them as Update with the reason "New cover". Turning
covers on for a big library re-copies its songs without artwork once;
the preview's size and time cover it, and the usual automatic-sync
limits ask first. `CardVerifier` skips copies with an embedded cover, as
it does converted ones.

**Card space.** About 50–100 KB per song at 500 px: roughly 0.5–1 GB on
10,000 songs without artwork of their own. The capacity bar counts it.

**Order of work.**
1. `style` in `AlbumCoverFeature` (saved and loaded; a style a newer
   version wrote reads as `folderImage`), and `embedded` turns folder
   images off (`AlbumCovers.folderImageRules`), with tests. **Done
   2026-12-07.** Nothing changes for any player yet: every built-in is
   `folderImage`.
2. M4A embedding for plain copies and conversions, the manifest
   fingerprint, the preview reason. With it, so `embedded` never means
   "no covers at all": the wizard's question (Features › Album covers:
   "Where does the player look for covers?"), the Covers footer's
   wording, and research sets `embedded` on the Y1 and Y2. **Done
   2026-12-07.** Plain copies get the cover by our own small MPEG-4
   writer (`MP4Cover`), not Apple's export: only `moov` is rebuilt, every
   other byte is copied as it is in the same pass, so the audio, gapless
   info and unknown tags are untouched. The manifest records the cover's
   key (the album's picture song, its edit date, a WAV's picture and the
   size) or that the copy was left as it is, so a file is checked for artwork once until it
   changes. The Y1 and Y2 get 480 px; the Snowsky Echo Mini 500 px and
   the Echo 600 px (docs/research/SNOWSKY.md).
3. The ID3v2 writer for MP3, with tests on real tag layouts (v2.3, v2.4,
   existing tags, padding). **Done 2026-12-07.** `ID3Cover` rebuilds
   only the tag at the front; the audio and any ID3v1 tag are copied as
   they are. No tag: a new v2.3 tag (the Echo shows MP3 art only from
   v2.3). v2.3 and v2.4 tags keep their version: the `APIC` frame goes
   into the padding when it fits, else the tag grows with 1 KB of fresh
   padding. A v2.2 tag is rebuilt as v2.3 (decided 2026-12-07: every
   player reads v2.3, the Echo needs it, and Shanling Q2 tests showed
   v2.2 trouble), each frame renamed from a fixed list of frames laid out
   the same in both versions; a tag with any other frame is left as it is
   so nothing is lost. Tag flags (unsynchronisation, extended header,
   footer) and tags that don't parse are left as they are too.
4. FLAC, with #129. **Done 2026-12-07.** Apple Music never gives FLAC,
   so today a FLAC copy is always a conversion; music from a folder (#83)
   will bring FLAC sources too.
   - **Worth it:** all four embedded-cover players (Y1, Y2, Echo Mini,
     Echo) play FLAC but not Apple Lossless, so today their ALAC songs
     become AAC (lossy) or WAV (no tags, no cover). FLAC keeps them
     lossless with tags and a cover.
   - **Player facts:** `flac` added to `AudioFormat` (written, not found
     in an Apple library), and to those four players' `playableFormats`
     with sources; others when their definitions are added or revisited.
   - **`FLACTags`:** works on any FLAC file. STREAMINFO and every other
     block are kept; a `VORBIS_COMMENT` block (title, artist, album,
     album artist, track and disc, year, genre, composer) is written when
     QueueSync made the file; a `PICTURE` block (front cover, baseline
     JPEG) is added only when the file has none, same rule as M4A and
     MP3; padding after. Audio frames are copied byte for byte. Plugs
     into `EmbeddedCoverWriter` for `.flac`.
   - **Converter:** AudioToolbox's FLAC encoder at the source's bit depth
     and sample rate, then `FLACTags`. The song's own artwork is carried
     over; otherwise the album's when covers are on.
   - **Menus:** FLAC appears in "Convert songs the {player} can't play"
     on players that play it, after Apple Lossless and before WAV.
     The first choice when the player doesn't play Apple Lossless
     (decided 2026-12-07: lossless with tags and a cover, though about
     3–4× the size of AAC 256; "Convert higher bit rate songs" still
     makes small AAC copies on purpose). The wizard's format list gets
     FLAC.
   - **Branch:** `flac`, stacked on `embedded-covers` (decided
     2026-12-07); merges after #149 and `embedded-covers`.
   - **Tests:** ALAC source and FLAC copy decode to the same samples;
     tags and cover read back through AVFoundation; an ordinary FLAC with
     tags and padding gets a cover; real files from the library.
   - **As built:** AudioToolbox's encoder (through `ExtAudioFile`,
     since `AVAssetWriter` can't write FLAC) keeps 16 or 24 bits and the
     rate, and fills in STREAMINFO's sample count and MD5 itself (checked
     against the PCM); it writes a vendor-only comment block and no
     padding. `FLACTags` replaces that block with the library's tags
     (keeping the vendor string), adds the picture after it, and puts
     4 KB of padding last; on a file with padding to spare the blocks fit
     in the old space and the audio doesn't move. A STREAMINFO saying 0
     samples gets the real count. Refused, so copied as is: an ID3 tag in
     front of "fLaC", a first block that isn't STREAMINFO, a block of type
     127 or running past the end, metadata over 16 MB. Tests: hand-made
     files (`FLACTagsTests`) and real conversions, 16-bit and 24-bit/96
     kHz, decoding to identical samples, read back by AVFoundation
     (`FLACConversionTests`).
   - **Left for #83** (noted there): reading FLAC tags into the library,
     converting FLAC for players that don't play it, and FLAC as a source
     format.

**Audiobooks and podcasts: music only.** Folder covers already cover
book and show folders (`FolderCovers`), but embedding adds almost
nothing there:
- **Audiobooks.** A book's cover can only come from the picture inside
  its own files: Apple Books keeps no other cover QueueSync can read. So
  a book either already carries its picture (it shows on an
  embedded-only player as it is) or has none to embed. The Y1 and Y2 are
  the only embedded-only players with audiobooks. The one gap: a book in
  several parts where only the first part has the picture. Copying it
  into the other parts would rewrite large files for a picture the
  player may only show once per book; left out until a device check
  shows the Y1 or Y2 needs it.
- **Podcasts.** No embedded-only player supports podcasts (the Y1, Y2,
  Walkmans and Mechen M30 all have them off), so there's nothing to do.
  Many episode files already carry the show's picture from the
  publisher.

**To check on a device (🔶):** the Y1 and Y2 show an added baseline JPEG
in the list and Now Playing, and the largest size each handles. The Y1
and Y2 audiobook screens: whether a book shows its cover from the first
part alone.

### 5.1.2 Audio limits (#165)

Some players play a format only up to a sample rate or bit depth: a
budget player may play FLAC at 16-bit 48 kHz but not a 24-bit 96 kHz
album. Two optional fields in `music` say so:

- `maximumSampleRate`: the highest sample rate in Hz, for example `48000`
  (at least 8000).
- `maximumBitDepth`: the highest bit depth of lossless audio, `16` or `24`.

They're player facts, set only from the maker's manual or another
trusted source, and left out when no source states them (most players);
a definition without them syncs as before. One limit covers every
format. A firmware's `music` block replaces the base one, limits and all.

A song over a limit counts as one the player can't play, even in a format
it plays ("Can't play on {player}: FLAC at 24-bit, 96 kHz"). With
**Convert songs the {player} can't play** on, a lossless song the Mac can
write is made again in its own format within the limits (24-bit 96 kHz
FLAC → 16-bit 48 kHz FLAC); anything else becomes the chosen target. Every
conversion on such a player is made within the limits: the rate drops to
the highest under the limit, in the same family when that's nearly as
high (96 → 48 kHz, 88.2 → 44.1 kHz on a 48 kHz player; 48 → 44.1 kHz on a
44.1 kHz one), and the bit depth to the limit (no dither). Songs only:
audiobooks and podcast episodes aren't checked. The custom player pages
don't ask for limits; they're kept when a custom player is edited.

### 5.2 Storage facts

- File systems the player reads: exFAT and FAT32 for the Q2; HFS+ and
  FAT32 for iPods, for example.
- Partition advice: the Q2 wants one volume on Master Boot Record. Other
  players may not care. A player that starts from a partition on its disk
  (`keepsFirmwarePartition`: an iPod's firmware partition, before its
  music volume) gets no layout advice, since erasing would leave it unable
  to start. `partitionSchemeVerifiedOnDevice` is `true` once the scheme
  was checked on a real player; until then a card on another scheme gets
  a grey note, not an orange warning (#152). Advice never says how to
  erase: it links to the player's Help page.
- Help page (`identity.helpPage`): the file in `docs/guide/players/`
  without ".md". Its **Card format** section is where the warnings'
  **How to Fix This** link goes: the player's own format option first, as
  its manual names it, what formatting removes on that player, and Disk
  Utility only as an alternative. A custom player has none and goes to
  the user guide's general section.
- Whether the connection hides the partition table. Over USB, the Q2's
  storage mode shows only the volume, so the layout can't be checked. A
  partition table that does show up there means the card was erased through
  the cable, which such a player can't read (checked on a Q2 and an R1), so
  it gets an orange warning (#408). That needs a USB signature: without one,
  the cable can't be told from a card reader.
- Mount path on the player (`/mnt/mmc` on the Q2), used in playlist paths.
  A player with more than one drive gives a mount path per drive (§7.1).
- Name rules: maximum bytes per name, characters to replace, whether a
  leading dot hides an item, case sensitivity.
- Free space to keep (Q2 Pod's Cover Flow needs 16 MB; QueueSync keeps
  200 MB).
- The app's own state folder name: `.queuesync` on every built-in player. A
  card with only Q2 Sync's `.q2sync` isn't synced (#388, `Q2SyncCard`), and
  that folder isn't in `appOwnedHiddenNames`, so beside `.queuesync` it's left
  alone like any other hidden folder.
- Where card-only music is looked for: the whole card (Q2) or only the
  music folders (the default, and always for custom players). An Android
  card is full of ringtones, recordings and app audio that QueueSync must
  not offer to delete.

### 5.3 Recognition

- **USB signatures** (zero or more): vendor and product IDs, manufacturer
  and product strings, disk vendor and model, plus how many must match.
  Today's Q2 rule (Ingenic plus Linux's storage-gadget IDs or disk name)
  becomes the Q2's signature, unchanged. A custom player usually has none.
  A signature can also name the **firmware** a matching drive must run
  (`firmware`, #181), when what it reports proves it: every Rockbox
  player's signature needs "Rockbox.org", which no maker's firmware sends,
  so it names `rockbox`, and the setup sheet starts on Rockbox. The HiBy
  R1's doesn't (HiBy's firmware and Sonix look the same over USB). The
  checker refuses a firmware the player doesn't have.
- **Fallback** (`isFallback`, built-in players only): a catch-all player
  that counts only when no other player's signatures match. The generic
  "Other Rockbox player" (#45) matches any device named "Rockbox.org";
  the Clip+, Clip Zip and iPod definitions always win over it.
- **Card reader only** (`cardReaderOnly`): the player never shows up as a
  drive (Android, §15 item 9), so the wording is about its card in a
  reader. Such a player has no USB signatures.
- **How to connect:** steps shown on the "Connect your player" page ("Set
  the USB switch to USB Storage…").
- **How to tell it apart:** text for the setup sheet when two players
  look alike, as Linux-based players often do.

### 5.4 Instructions

Steps on the player itself, written into the definition because only the
definition knows them: update the library, import playlists (shown only
when playlists are imported), refresh covers, where covers show
(`coversNote`), find the firmware version, install a firmware file
(`firmwareUpdateMenuPath`, plus `firmwareUpdateBattery`, the percentage the
player needs first, and `firmwareRecovery`, a sentence on starting the
update by hand if the player won't start; the checker refuses a battery
level outside 1–100). Each is optional. When a player has none, the app shows a general line ("If new
music doesn't appear, update the library on your player"). Custom players
can type their own in the wizard.

### 5.5 Extensions

Named pieces of code a built-in firmware switches on:

| Extension | Used by | Notes |
|---|---|---|
| `firmwareInstall` | Q2 (both firmwares) | Compiled out without `FIRMWARE_INSTALL` |
| `firmwareUpdateCheck` | Q2 Pod | Compiled out without `UPDATE_CHECK` |
| `podDataBackup` | Q2 Pod | Back up and restore Q2 Pod's own data |
| `coverFlowRefresh` | Q2 Pod | Cover Flow step after covers change |

An extension's state on a card (the firmware version you typed, a pending
install, a dismissed release) lives in that extension's own section of
the saved card, not as loose fields on every card.

Most extensions are asked of the card's firmware (`profile.extensions`).
`podDataBackup` is asked of the player (`extensionsOnAnyFirmware`): its
section and menu items stay on Q2 stock, so data backed up on Q2 Pod can
be restored before or after switching (decided while building #6). Device
menu items are hidden only when a connected card's player lacks the
extension; with no card connected they show, dimmed. Without
`coverFlowRefresh`, the Covers section shows the firmware's
`instructions.coversNote`, or a general line.

### 5.6 Firmware sources

A firmware with the `firmwareInstall` extension has a `firmwareSource`
section, so the facts the install and update-check code needs are data,
not Swift constants, and the catalog can fix a moved page without an app
release (#50). The code keeps the mechanics (download, checksum, unzip,
copy to the card, the question after an install); the section says where
and what:

| Field | Meaning |
|---|---|
| `downloadPage` | Where people get the firmware. A link only: never read or downloaded from |
| `isStock` | The maker's own firmware: a checked copy is kept on the Mac and offered before a custom firmware goes on |
| `versionPrefix` | Written before the version in names ("Shanling (stock) V1.36") |
| `updateCheck` | A stable release feed: `{ "kind": "githubRelease", "repo": "owner/name", "asset": "update.tar" }`. Stable sources only (#44) |
| `recoveryHelp` | A page on recovering a player that won't start after an install |
| `summary` | A sentence or two on what the firmware is, for the install sheet |
| `image` | How the file is recognised: its `format` (below), `fileName` on the card, and `minSize`/`maxSize` in bytes |
| `knownFiles` | Files recognised by their checksum alone, for a format whose file carries no version: `[{ "version": "1.6", "size": 41652224, "sha256": "9aad…" }]`. An optional https `url` on an entry lets QueueSync download that exact file itself (the R1's stock 1.6, #93); it's kept only if its size and checksum match |
| `downloadPageName` | Set when `downloadPage` isn't the maker's ("a community copy on GitHub"): the wording names it instead of "HiBy's page". Start it with "a": the stock-first step says "the community copy on GitHub may go away" |

`image.format` says how the file is laid out:

- **`shanlingTar`** (the default when `format` is left out: the Q2): a tar
  whose first entry `infoEntry` holds the `model` line, then the version,
  written in `versionStyle` (`dotted` "V1.36" or `compact` "V1890").
  `versionStyle` tells a player's firmwares' files apart, so no two of its
  firmwares share one.
- **`hibyOTA`** (the HiBy R1): an ISO 9660 image whose `ota_v0` folder
  holds the kernel and root file system in checksummed pieces
  (docs/research/HIBY_R1.md). `partitions` (`kernel`, `rootfs`) are the
  largest each may be, in bytes. `compatibility` ("hiby_r1"): if the file
  has `ota_compatibility.in`, its line must start with this; its absence
  is allowed. The file carries no version, so it's confirmed only by its
  SHA-256: a `knownFiles` entry, or the digest GitHub gives for the
  `updateCheck` release.

```json
"image": {
  "format": "hibyOTA", "fileName": "r1.upt",
  "minSize": 20000000, "maxSize": 60000000,
  "partitions": { "kernel": 5242880, "rootfs": 47185920 },
  "compatibility": "hiby_r1"
}
```

In Swift, `FirmwareSource.ImageCheck` is an enum (`.shanlingTar(TarCheck)`,
`.hibyOTA(OTACheck)`) with `fileName`, `minSize` and `maxSize` on both.

An `updateCheck` without the `firmwareUpdateCheck` extension is allowed:
switching to the firmware downloads the latest release, but no update
notices show (Sonix, which updates itself). The update-notice check takes
every firmware with both (`InstallableFirmware.withUpdateNotices`) that at
least one saved card runs (`watched(by:)`, #84), and keeps a release per
firmware; firmware install's latest release
(`FirmwareInstaller.releaseFirmware`) needs only the feed.

The checker refuses a source on a custom player, a link that isn't https,
an impossible size range, a bad repository name, a firmware with
`firmwareInstall` but no source, a format's fields left empty (a tar's
`infoEntry` or `model`; an OTA image's `partitions` or `compatibility`), a
stock `hibyOTA` firmware with no `knownFiles` (it could never be
confirmed), a `knownFiles` checksum that isn't 64 lowercase hex digits or
a repeated version or checksum, a known file's `url` that isn't https, an empty `downloadPageName`
(`badFirmwareSource`), and one checksum listed by two firmwares of a player
(`sharedKnownFile`). The Q2 and the HiBy R1 have sources today.

In code, `InstallableFirmware` is a built-in firmware with
`firmwareInstall` and a source (`InstallableFirmware(profile:)`,
`.all(for:)`, `.stock(for:)`). The install sheet works on the connected
player's list; a firmware file's saved record (`FirmwareImageInfo`) keeps
its player and firmware IDs (older records with only `kind` load as the
Q2's). The firmware screens' text (install sheet, the General tab's
Firmware Updates, the setup window's stock box) comes from the definition
through `FirmwareWording`: the player's `shortName` and `maker` ("Shanling's
firmware", "Shanling's page"), `image.fileName`, the running firmware's
`instructions.firmwareUpdateMenuPath` (its last item, "TF card update", is
the update's name) and the firmwares' names. No new fields: the stock
firmware is always the maker's. The wording test has no firmware exemption.
Each player's stock copy is saved on the Mac in its own folder, under its
stock firmware's `image.fileName` (`Firmware/<player id>/<fileName>`).
Still Q2-shaped: one checked release feed (the first firmware with
`updateCheck`).

---

## 6. Content kinds

Today music, audiobooks, podcasts and photos are four parallel sets of
files. Each has a library source, a selection, "marks" for the browser's
On Q2 column, a planner, a Q2-page tab and a sidebar browser. They follow
the same pattern but aren't connected by anything except copying.

The design names that pattern as one interface, `ContentKind`, and keeps
the four kinds in a registry:

- **ID and display:** name, icon, tab title.
- **Feature block:** which block in the profile turns it on.
- **Library source:** Apple Music, Apple Books, Apple Podcasts, Photos;
  for video later, perhaps the TV app or a folder.
- **Selection:** what the user ticked, saved per card.
- **Planner:** what to copy, keep and remove, from the selection, the
  manifest and the card scan.
- **Manifest section:** its own part of the card's record.
- **Tab and browser:** the Q2-page tab and the sidebar browser,
  following the Music browser pattern.

The tab bar shows every registered kind whose block **some firmware of
the player** has (decided while building #6). A kind the card's own
firmware lacks keeps its tab, which says what's needed (Q2 stock's
Audiobooks, Podcasts and Photos tabs say they need Q2 Pod); a player with
no such firmware gets no tab. Settings, planning, the sidebar and the
path guard use only the card's own firmware's blocks. Adding video means
writing one new kind and one new block. Nothing existing changes.

**As built (#6):** `ContentKind` is a fixed `enum` with exhaustive
switches, so a new kind makes the compiler list each place that needs an
answer: title, icon, folder, its choice in the sync settings, the path
guard's folder rule, the tab view and the sidebar footer line. Library
sources, selections, planners and manifest sections stay as they were,
one per kind; they move behind the registry when a second connection or
video needs it.

---

## 7. Connections

**Drive** (built now): the player's storage is a mounted volume.
QueueSync writes files and folders, guarded by `PathGuard`. Everything
in the app today is this connection.

**iPod database** (later): stock iPod software doesn't scan folders. It
reads Apple's own database on the iPod (`iPod_Control`), so songs need
database entries, not just files. A different writer, behind the same
planner.

**MTP** (later, research first): Android over USB. macOS has no built-in
support, so it needs a USB library and the USB entitlement, possibly
direct download only. Until then, Android works by card reader.

**What stays the same across connections:** the planner's input and
output. It produces "these songs, books, photos should be on the player",
and the connection decides how to make it so.

**What to do now:** keep the existing drive code where it is, but keep
the line clean: new code must not mix "what should be there" with "how
to write files". Don't build an abstract connection layer until the
second connection exists. Designing it from one example usually gets it
wrong. The iPod issue will extract it.

**Card identity:** a drive is recognised by its volume UUID. An iPod
database or MTP device has a serial number instead. The saved card's ID
becomes a small tagged value (`.volume(UUID)` now) so others can be
added.

**Players with more than one drive:** see §7.1.

### 7.1 Players with more than one drive (#19)

**Status:** accepted 2026-12-01. Step 1 (data) built 2026-12-01; step
2a (recognition, in Core) and 2b (the setup sheet) built 2026-12-01;
step 3 (grouped sidebar, player-wide settings) built 2026-12-01; step 4
(connecting, syncing and ejecting every drive) built 2026-12-01; step 5
(duplicate warning, wording, the wizard question) built 2026-12-01; step 6
(Rockbox on the Sansa Clip+ and Clip Zip) built 2026-12-01. Done.

**Why now.** Four researched players have built-in memory plus a microSD
slot, and each shows up on the Mac as two USB drives. The player reads
music from both and lists them in one library, so both are real places
for music:
- Innioasis Y2 (#31): 64 GB built in, plus microSD.
- Sony NW-A45 / A55 and WM1A / WM1Z (#39): built-in memory, plus microSD.
- Rockbox on the Sansa Clip+ / Clip Zip (#40): small built-in memory,
  plus microSD.
- Cowon Plenue D2 (#43): 64 GB built in (to verify), plus microSD.

Built-in memory is often the bigger drive, so "card only" leaves most of
the space unused.

**How it looks in Finder today.** Each drive is its own disk in the
sidebar, as if a USB stick and a card reader were plugged in together.
Sony's manual names the built-in memory **WALKMAN** and tells you to pick
the card's disk instead to put music on the card; SanDisk's Clip+ manual
calls the card a second removable disk with the card's own name. That
name is whatever the card was formatted with (often NO NAME or Untitled),
so nothing in Finder says it belongs to the player. The manuals cover it
in a line or two.

**What happens today** (each drive can already be set up as its own
card, but QueueSync doesn't know they belong together):
- **One mount path per player** (`StorageFacts.mountPath`). The built-in
  memory and the card sit at different paths on the player, so absolute
  playlist paths are wrong on one of them. Relative paths are fine.
- **One drive at a time** (`DeviceMonitor.connected`). Both drives
  mount together. One connects, the other waits in the sidebar
  (`otherKnownVolumes`) until the user switches. Auto-sync syncs only the
  connected one.
- **No roles.** The setup sheet asks about two unknown drives. Nothing
  says which is built in and which is the card.
- **Duplicates.** The player scans both drives. An album chosen for both
  shows twice, with no warning.

**The proposal: drives as roles.** Each drive stays its own saved card,
with its own selections, playlists and settings. The player definition
lists the drives the player has, and QueueSync groups a player's drives
together.

**Not in this step** (a bigger later option, built on this one): one
selection spread over both drives (filling the built-in memory, then the
card), playlists mixing songs from both drives, and moving songs between
drives.

#### In the player definition

`storage.drives`: a list, each drive with:
- **ID and role:** `builtIn`, `card` or `disk`, plus the name shown
  ("Built-in", "Card"). `disk` is a player's one disk that isn't a card
  (an iPod's hard disk): it must be the only drive.
- **Its word** (optional): what the app's text calls the drive, `word`
  for sentences ("free on the iPod") and `titleWord` for titles and
  buttons (`word` as it is if left out: give `titleWord` when it needs a
  capital). Without one, the role's:
  "card", "built-in memory", "disk".
- **Its own storage facts** where they differ: mount path on the player
  (for playlists), file systems, partition advice, free space to keep.
  Anything not given comes from the player's storage facts.
- **What it holds** (optional): the content kinds this drive can hold,
  by default all the player's. A Rockbox firmware file, for example, goes
  only on the built-in drive.
- **How to recognise it** (optional): volume name, disk model, a size
  range (built-in memory has a fixed size).

A definition without `drives` has one Card drive with the player's
storage facts. The Q2, the HiBy R1 and every saved custom player stay
exactly as they are, and their JSON doesn't change. The checker requires
unique drive IDs, at most one Built-in drive and one Card drive for now,
and a mount path on every drive when playlists use absolute paths.

Folder names (`Music`, `Audiobooks`, …) are the same on every drive. No
known player needs them to differ, and per-drive folders can be added to
the data later.

#### Telling the drives apart

1. **In a card reader**, the drive is always the Card. Built-in memory
   can't be in a card reader. This holds only for a player QueueSync
   recognises over USB: a custom player has no USB signature, so plugged
   in by cable it looks the same as a card reader.
2. **A drive already set up** from a sibling (the same USB device) makes
   the new one the player's other drive.
3. **Through the player**, the drive's recognition hints from the
   definition (disk model, volume name, size) decide when only one
   drive matches.
4. **Otherwise the setup sheet asks** "Which drive is this?", showing
   each drive's name and size. It asks once, and the answer is saved.

To know that two mounted drives come from the same player, QueueSync
reads the USB device they hang off, which is added to `DriveIdentity`.
Two drives with the same USB location ID are siblings, unless both report
a serial number and the numbers differ.

#### Saved data

Each card in `devices.json` gains `driveID`. A card saved without it is
on the player's only drive (or its Card drive). The field is optional and
an older app keeps it as an unknown field, so no schema bump and no
migration.

#### Setting up

- When a player's drives mount together, **one sheet sets up both**: the
  player and firmware are asked once, then one row per drive with its
  role and size, each with a tick (both on by default) so a drive can be
  left out.
- **Grant access is per drive.** The sandbox needs its own bookmark for
  each volume, so the user sees one Open panel per drive. The sheet says
  so up front ("click Allow Access twice, once for each drive").
- A drive that turns up later (a card put in after setup) gets the sheet
  with the player and firmware already filled in, asking only which drive
  it is.

#### Sidebar and device page

- **One row per player, with its drives under it:** "Y2" › "Built-in",
  "Card". A player with one drive looks as it does today.
- **One name for the player** (#409), on both drives' pages and everywhere
  else: the one chosen in QueueSync, or the short name. Where a menu lists
  both drives, the drive follows it: "Y2 · Built-in", "Y2 · Card".
- Each drive's page is today's device page: the Q2 page's tabs, the
  selections, the capacity bar.
- **Player-wide settings:** the name, firmware, firmware install, auto-sync and
  album covers (the player's firmware reads covers the same way on both
  drives). Changing one on either drive changes it on both. Everything
  else (selections, playlists, the import settings) stays per drive.

#### Connecting, syncing, ejecting

- `DeviceMonitor.connected` holds **one player with one or more connected
  drives**, plus which drive is showing. This is the largest change: it
  touches connecting, auto-sync, ejecting and every view that reads
  `connected`.
- **Plugging in syncs every connected drive in turn.** There's one sync
  sheet and one log, with a section per drive.
- **Ejecting ejects all the player's connected drives.** The player stays
  in storage mode until every drive is unmounted (to check per player).
- Two different players connected at once behave as today: one shows,
  and the other waits in the sidebar.

**Only some drives connected** is normal, not an error. The usual case:
the card is taken out and put in a card reader.
- Each drive is matched by its own volume UUID, so the card is still
  found as that player's Card drive. Nothing waits for the other drive.
- The missing drive shows in the sidebar as not connected ("Y2 ›
  Built-in", greyed out). The connected one works as usual.
- The card syncs on its own: its selections, playlists and settings are
  its own. Its playlists keep the card's mount path on the player, since
  they're read once the card is back in the player.
- The duplicate warning still checks the missing drive's saved selection.
- Eject ejects only what's connected.
- Anything that needs another drive says so instead of being offered.
  (The example planned here, "Connect your Clip+ by USB to install
  firmware", was dropped: QueueSync doesn't install Rockbox, decided
  2026-12-01. No built-in player needs it yet, so `holds` stays unused.)
- Setting up through a card reader first sets up only the Card drive.
  When the player is later connected by USB, its built-in drive turns up
  as a new sibling (the card is now on the same USB device), and setup
  asks only about that drive.

#### Playlists, duplicates, card-only music

- **Playlists:** each drive's playlists list only songs on that drive,
  written with that drive's mount path into its own playlists folder.
  A playlist chosen for both drives shows twice on the player, so it's
  covered by the duplicate warning.
- **Duplicates:** the sync preview warns when something chosen for this
  drive is also chosen for a sibling drive, from the sibling's saved
  selection even when it isn't mounted ("Also on Built-in: 3 albums. The
  player will list them twice."). A warning, never a block.
- **Card-only music** is looked for on each drive separately, as today.

#### Wording

App text says "card" for where QueueSync syncs to ("Eject card", "music
only on the card"). That's wrong for built-in memory or a hard disk, so
those texts use the drive's word from the profile: "card", "built-in
memory", or the drive's own `word` ("iPod": **Verify iPod…**, "free on the
iPod", the General tab's **iPod** section). Text about card readers and
taking a card out is only for a drive with the `card` role: a disk that
isn't recognised over USB (an iPod in Apple's disk mode) is worded as a
plain connection ("Connected", "Eject, then unplug the iPod").
`WordingTests` guards it (#64).

#### Custom player wizard

The Storage facts gain one question: "Does your player also have built-in
storage?". A yes adds a Built-in drive with its own mount path (needed
only for absolute playlist paths). The default is no, so new custom
players have only a card.

#### To check on a real device (🔶 until then)

For each of the four players: the two drives' volume names and disk
models, whether they hang off one USB device, each drive's mount path on
the player, and whether the player leaves storage mode only after both
drives are ejected. These are added to `docs/DEVICE_CHECKS.md` when the
first two-drive player is defined.

#### Order of work

Each step leaves the app working, with the Q2 and the R1 unchanged.

1. **Data:** `drives` in the definition and checker, `driveID` on cards,
   the mount path per drive in playlists, and tests. After this, a
   two-drive player works with each drive set up as its own card and
   correct playlist paths. **Done** (2026-12-01). Nothing sets a card's
   `driveID` until step 2's setup asks which drive it is; `holds` and the
   recognition hints are recorded and checked but not yet used.
2. **Recognition and setup:** sibling drives, "Which drive is this?", a
   card reader always meaning Card, and one sheet for both drives.
   - **2a, recognition (Core): done** (2026-12-01). `DriveSiblings` and
     `DriveMatcher` (`Core/Device/DriveMatcher.swift`), the USB location
     ID and serial number in `DriveIdentity`, and `driveID` saved by
     `rememberAccess`. Decided at review: a card reader means Card only
     for a player with USB signatures (a custom player plugged in by
     cable looks the same as a card reader), and a drive already set up
     from a sibling makes the new one the other drive, shown as a line,
     without asking. Where the hints rule out one drive and say nothing
     about the other, the other is chosen.
   - **2b, the setup sheet: done** (2026-12-01). The sheet asks which
     drive (a line when it's sure), sets up a player's new drives
     together (one row each, both ticked, one Open panel each), and asks
     only which drive for a drive whose sibling is already set up (also
     while that card is connected, once nothing is using it). A drive
     unticked is postponed, like Later. Checked in the app with a
     Debug-only test player, "Test Player (two drives)" (`DebugPlayers`),
     a Q2 copy with the Q2's USB signature: renaming the card "BUILTIN" or
     "TESTCARD" picks its drive. The sheet for two drives at once needs a
     real two-drive player. The USER_GUIDE text for the drive question
     waits for step 6, when a user can first reach it.
3. **Grouped sidebar,** with firmware, auto-sync and album covers
   player-wide. **Done** (2026-12-01). A player's saved drives share a
   `playerGroupID` (set at setup from a saved sibling on the same USB
   device), so they're found together when only one is mounted. The
   connected row shows the player's name, with every drive the definition
   lists under it: the one showing, others mounted (click to switch, still
   one connected at a time until step 4), and the rest greyed (not
   connected, or not set up). Firmware, auto-sync, album covers and the
   firmware update state are copied to every saved drive. A firmware file
   waiting on a drive stays that drive's; confirming it installed sets the
   new firmware on every drive. Decided at review: a drive never set up
   still shows, greyed.
4. **Connecting, syncing and ejecting every drive** (`DeviceMonitor`,
   `AutoSyncController`, the sync sheet). **Done** (2026-12-01).
   `DeviceMonitor.connectedDrives` holds the player's mounted drives
   (`ConnectedPlayerDrives`, `Core/Device/ConnectedPlayerDrives.swift`),
   and `connected` is the drive showing. The sidebar selects the player by
   `playerKey`; a connected drive's line shows it without reconnecting.
   Plugging in runs the connect behaviour once, after all the drives are
   in; a drive that mounts later joins quietly. One sync goes through
   every connected drive (`DriveSyncQueue`), showing each while it syncs:
   its own preview, "Next Drive" when it's up to date, one log with a
   section per drive, one result with a line per drive. A drive that
   stops ends the sync. Eject unmounts every connected drive; one that
   fails stays connected and the error names it. Decided at review:
   auto-sync syncs every drive, stopping at a drive that needs review and
   going on (still automatically) once it's applied; Sync always does
   every connected drive; one log with sections; one sidebar row for the
   player. "Connect your Clip+ by USB to install firmware" was planned
   for step 6 and dropped (QueueSync doesn't install Rockbox). Not seen
   in the app: two drives at once needs a real two-drive player; Core
   tests cover the rest.
5. **Duplicate warning, wording, and the wizard question.** **Done**
   (2026-12-01). The preview's warning comes from `SiblingDuplicates`
   (`Core/SyncEngine/SiblingDuplicates.swift`): music by resolved songs (an
   artist on one drive and its album on the other overlap), named by
   album; playlists, audiobooks and podcast episodes by what each drive's
   saved selection chooses from the same library reads. Photos aren't
   compared (players show them in a gallery). Wording: `PlayerWording.drive`
   says "card", or "built-in memory" on a Built-in drive, or the drive's
   own word ("iPod"), in the sync sheet, the capacity bar, the card-only
   labels, the eject message and help, the sync notifications, the General
   tab's section and Verify, the sync window's messages, and the sync
   engine's own messages (Verify results, the sync summary, safety and
   auto-sync reasons, refusals, a damaged record); `WordingTests`
   guards those files. Card format and card reader text stays. The
   wizard asks on its Folders page ("My player also has built-in storage"),
   with the built-in storage's own mount path on the Playlists page for
   absolute paths; no recognition hints, so setup asks which drive. While
   a card uses the player it can be turned on but not off. Decided at
   review: all as suggested.
6. **The first two-drive player: Rockbox on the Sansa Clip+ / Clip Zip
   (#40),** as the proof. The maintainer has none of the four players, so it's
   defined from research (🔶). **Done** (2026-12-01). Two players,
   `sansaClipPlus` and `sansaClipZip`, with one Rockbox firmware
   definition every Rockbox player repeats (since #55, the same values in
   each JSON entry, with a test against drift; see
   `docs/research/ROCKBOX.md`); research in `docs/research/ROCKBOX_CLIP.md`.
   Recognised by SanDisk's USB IDs plus Rockbox's manufacturer
   "Rockbox.org", so a Clip on SanDisk's firmware isn't taken for one.
   Drives: Built-in at `/` (disk model "Internal Storage", at most 9 GB)
   and Card at `/<microSD1>` ("SD Card Slot"), so setup tells them apart
   without asking. Playlists are relative `.m3u8` in `Playlists`; covers
   only on the Clip Zip (the Clip+ has no album art); audiobooks and
   podcasts with Rockbox's Automatic Resume; FAT32 only. Decided at
   review: Rockbox only (no SanDisk firmware), no firmware install at all,
   the Clip Zip its own player. DEVICE_CHECKS §13 has the rows for all
   four two-drive players; the USER_GUIDE explains two drives, and each
   Clip has a Help page. Sync tests now run on every drive of every
   built-in player.

   Later (2026-12-02): Rockbox on the iPod 5th generation (#52, one
   drive; the iPod classic and iPod mini followed on 2026-12-11, #155, each
   its own entry with its own USB product ID), then **"Other Rockbox player"** (#45, `rockboxPlayer`): any
   device named "Rockbox.org" that no model matches (`isFallback`). Two
   drives: Card by the disk model "SD Card Slot", Built-in with no hints,
   so any other disk (flash players' "Internal Storage", hard drives' own
   names) is taken for it without asking. Covers at 240 px, no size
   limits, never erase advice (`keepsFirmwarePartition`). Not offered as a
   custom player start that keeps recognition: custom players never have
   USB signatures. Then the HiFi Walker H2 / Surfans F20 on Rockbox (#29,
   #35, `hifiWalkerH2`): five brands of one player share one USB ID, so
   one definition, named for the two best known. One drive, the card.
   Then the Innioasis Y1 on stock (#30, `innioasisY1`), the first
   built-in player with no USB signature (its identity isn't published):
   chosen by hand. Minimal: music (MP3, AAC) and audiobooks; the rest
   off and ❓ until a device check. Then the Innioasis Y2 on stock
   (#31, `innioasisY2`): the Y1's music app, so the same minimal
   definition, also chosen by hand. At first one drive, the card
   (`/storage/sdcard1`); its 8 GB built-in memory (`/storage/sdcard0`)
   was added as a second drive with no hints, as the Plenue D2's (#58).

Steps 1 and 2 could ship on their own if the rest has to wait.

#### Decided at review (2026-12-01)

1. **Player-wide settings:** firmware, firmware install, auto-sync and
   album covers.
2. **Leaving a drive out:** both drives are ticked by default at setup.
   Finder already shows both, and the player lists both in one library.
   Each row names the drive by role and size ("Built-in, 8 GB", "Card,
   128 GB"), so a card called NO NAME isn't a puzzle.
3. **First player** (step 6): Rockbox on the Sansa Clip+ / Clip Zip
   (#40).

---

## 8. Setting up a player

**Which drives are offered.** Today a drive must be exFAT or FAT before
anything else is asked (`VolumeInfo.swift:155`). That rule is a Q2 fact
and would hide a Mac-formatted iPod. It splits in two:
- **Always** (safety): never the startup disk, never an internal fixed
  disk, must be removable or ejectable, must have a UUID.
- **Per player** (after the player is chosen): the file system. A
  mismatch is a clear warning in the setup sheet, not silence.

**The setup sheet asks, in order:**
1. **Which player?** Built-ins, then custom players, then "Other… (set
   up a new player)", which opens the wizard. Preselected when a USB
   signature matched. In a card reader nothing can be detected, so the
   user picks.
2. **Which firmware?** For every built-in player, even one with a single
   firmware: its firmwares, then **Other or modified firmware…** (§8.1).
   It starts on the firmware a USB signature proves (#181), else the
   maker's own (ID `stock`), else the player's only firmware (#200).
   Custom players skip this step.
3. Grant access, as today.

The sheet's title and text name the player once it's chosen ("Is this
your HiBy R1?"). Before that it says "your player".

### 8.1 Firmware QueueSync doesn't list

Players often run community firmware instead of the maker's: Q2 Pod on
the Q2, Sonix and its forks on the HiBy R1 and R3 Pro II, Rockbox on many others. Some
change what QueueSync writes (Sonix adds podcasts in `Podcast`; audiobooks go
in `Audiobooks` on HiBy's firmware too), and new forks keep appearing. QueueSync doesn't
try to keep up with them all ("Unknown or modified firmware", #22).

**The bar for a built-in firmware.** All three must hold:
1. It changes what QueueSync writes: folders, playlist format, or extra
   content kinds.
2. It looks set to last, and people use it. Niche firmware dies
   quickly and leaves its users stranded (#72). Check, at research time
   and again at each release; the first three count most (decided
   2026-12-27, #391):
   - **Sustained activity:** releases over several months, not one burst.
   - **People behind it:** more than one active contributor, or a
     project big enough to outlive its lead.
   - **A way back:** a documented recovery or return to stock.
   - **Community use:** GitHub stars, forks and release downloads, and
     threads on Head-Fi, Reddit and the player's forums. Downloads are one
     hint, with no set number to reach.
   - **Open releases** the app can download, check and confirm.
3. It's documented well enough to research (principle 9).

**Listed isn't the same as installed.** A firmware can pass the bar and
still get no install button: its owners install it themselves, from its own
page. Sonix on the HiBy R3 Pro II is listed that way (#391): the player
doesn't check that an update is meant for it, HiBy's own file for it has no
known checksum, and the install can't be tested here. QueueSync never puts a
firmware file on a drive it doesn't sync (decided 2026-12-27).

A firmware that later falls below the bar is retired, not deleted
("Retire a single firmware", #73: closed for now on 2026-12-08, since
every third-party firmware listed is active; reopen it when one falls
below the bar).

**The player counts too.** A popular player lowers the risk of a young
or one-person firmware: a big user base forks a firmware when its
maintainer stops (Sonix had 111 forks at three months old), and draws
new projects. It can offset weak points under "people behind it", never
a lack of real use of the firmware itself. Player signals:
- **Community size:** its Head-Fi thread (pages, views), Reddit posts
  and members where it has its own subreddit.
- **On sale:** still sold new, and review counts at the big stores.
- **Scene:** how many firmwares, themes and tools exist for it.

For the firmware, count **downloads per release**, not the total: users
re-download every release, so a project with many releases inflates its
total. Per-release downloads are roughly the active users who update.

Checked 2026-12-04 (GitHub numbers on that day):

| Firmware | Since | Stars / forks | Contributors | Recent activity | Downloads | Player | Verdict |
|---|---|---|---|---|---|---|---|
| Rockbox | 2002 | 775 / 334 (GitHub mirror) | Many, long-standing | 100+ commits in Nov 2026 | From rockbox.org | Many players, mostly discontinued | Passes |
| Sonix (HiBy R1) | Sep 2026 | 137 / 111 | 15; top three 47 / 22 / 10 commits | 65 commits in Nov 2026; 3 releases in Nov | ~1,000 / 700 / 540 (v1.3.3 / .2 / .1) | R1: out since late 2024, ~$85; Head-Fi thread 48+ pages | Passes, young: recheck each release |
| Sonix (HiBy R3 Pro II; checked 2026-12-26) | Sep 2026 | 190 / 151, for both players | 18; top three 77 / 22 / 12 commits | 45 commits in Dec 2026; 5 releases since Nov 19 | 218 / 135 / 75 (v1.3.4 / .3 / .2), R3 Pro II file only | R3 Pro II: out since Sep 2025 | Passes: the R1's project; few users on this player. No install button (#391) |
| Q2 Pod (Shanling Q2) | Sep 2026 | 280 / 40 | Mostly one maintainer (3,379 commits; next 228) | 100+ commits in Nov 2026; ~15 releases in Nov | 250–730 per release | Q2: new in 2026, ~$269; wide press coverage, no Head-Fi thread found | Passes on use; one maintainer, offset by a new, widely covered player |
| Compás OS (HiBy R1) | | | | | | R1 (as Sonix) | Not checked; not added |
| HiBy R1 Audiobook Mod | Jun 2026 | 30 / 4 (2026-12-09) | One | Burst in Jul 2026; last release Sep 2026 | ~220 (v2.0.30) | R1 (as Sonix) | Fails: one person, fading. Not added (#23) |
| GabagoolOS (HiBy R1) | Nov 2026 | 22 / 4 (2026-12-09) | One | ~40 commits since late Nov | ~150 (v1.5) | R1 (as Sonix) | Rockbox: covered by "Based on: Rockbox" (#51) |

A firmware that only changes the look, the sound or the extras syncs
like stock and gets no entry. The firmware hint (`firmwareHint`) can say
so, and name the common ones ("Sonix has its own look").

**Everything else: "Other or modified firmware…".** The last row of the
firmware step opens the wizard (§9), started from the player's first
firmware (what it ships with) and named "<player> (<firmware>)", e.g.
"HiBy R1 (Rage-os)". The user changes only what their firmware does
differently and saves it as their own player; the card then uses it.
The wizard's safe copy already applies: no USB signatures (the built-in
player still recognises the hardware), no extensions, its own state
folder, card-only music looked for only in its own folders.

**Not done:**
- **Detecting the firmware.** Over USB a modified firmware looks like
  stock (Q2 Pod reports the Q2's identity unchanged). The user says
  which, once, at setup.
- **Card hints** ("Card hints for which firmware a player runs", #49,
  closed 2026-12-07). The files a firmware leaves on the card show that
  it ran there once, not that it runs now: after a switch back to stock,
  the other firmware's folders stay, and a hint would point to the wrong
  firmware. Dates don't help (many players have no clock). Stock leaves
  almost nothing distinctive, so a hint would only be right on a card
  that never switched. It would also need access to the card before the
  firmware step. What a firmware leaves behind is still useful for
  cleaning up after a switch ("After switching firmware, offer to remove
  content…", #46); seen on real cards (2026-12-07): Sonix keeps hidden
  `.local`; Q2 Pod keeps hidden `.q2`, `.coverflow`, `.sldp`,
  `.scrobbler.log`, `.ratings.tsv` and more. Neither writes the `Q2Pod`,
  `sonix_player` or `batlog.txt` that research suggested.
- **Tracking versions.** A definition describes a firmware's current
  release. A fact that needs a minimum version says so in its note
  ("needs 1.2 or later").

**As built (2026-12-07, #48): "Based on".** Opened from "Other or
modified firmware…", the wizard's Start From shows that player with
**Based on** radio buttons instead of its firmwares: each of the player's
own firmwares (the first chosen, as before), **Rockbox** unless the player
already lists it, and **Not sure (music only)**.
- Rockbox takes the generic "Other Rockbox player" entry's firmware rules
  (features, playlists, instructions) on this player's hardware: its
  identity, storage, drives and photo screen size. Drive mount paths are
  dropped (they belong to the other firmware). It leaves alone what either
  firmware leaves alone, except the chosen firmware's own folders: stock
  may reserve a `Playlists` folder that Rockbox syncs into.
- Not sure copies only the first firmware's music feature (folder and
  formats): a wrong guess costs a feature, never a damaged card.
- No "family" field: every fork found is based on a firmware the player
  already lists (Sonix forks on the R1) or on Rockbox. One can be added if
  a third shared family turns up.
- Only the families of this player plus Rockbox are offered, not every
  firmware of every player: those are tied to other hardware. Rockbox
  needs nothing from "Rockbox: which players it runs on" (#47), since this
  player's own hardware facts are used.
- Built-in players, cards already set up and saved custom players don't
  change.

**Later:** sharing custom players as files ("Import and export player
definitions", #18), so users can pass working definitions around; a
popular one can become built-in after research. Moving a card from a
custom player to a built-in firmware added later, without forgetting
the card.

docs/COMPATIBILITY.md says what to do with a firmware it doesn't list.

**As built (2026-12-01, #22):**
- Nothing was preselected in the firmware step, even for a single
  firmware. Changed by #200: it starts on the proven firmware, else
  `stock`, else the only one. Custom players skip the step.
- The wizard suggests "<player> (Other firmware)" as the name, focused for
  typing over, and keeps the player's short name and icon (so "your Q2"
  and "On Q2" still read right). Start From is preselected and still shown.
- Saved: the setup sheet selects the new custom player. Cancelled: the
  previous firmware choice comes back.
- The device page's firmware picker is unchanged (only for more than one
  firmware, no "Other…"): moving a card to a custom player changes its
  state folder, which is the "Later" item above. Until then the user
  forgets the card and sets it up again.
- The wizard's Start From lists every firmware of every built-in player,
  even a single one, as "Player · Firmware". (Changed by #53: a player
  pop-up, then the firmwares as radio buttons; see §9.)

---

## 9. The custom player wizard

A few short pages, each with sensible defaults:

1. **Name and icon.** "My Sony Walkman", plus a short name.
2. **Start from:** a blank player, a built-in player, or another custom
   player. Copying fills in every answer below. Like the setup sheet, the
   player chooser (#151: a button showing "A Blank Player" until one is
   chosen; the sheet lists "A Blank Player" first, then each maker's
   players, with search), then a built-in
   player's firmwares as radio buttons, the first chosen (#53).
3. **Features:** tick Music (always on), Playlists, Audiobooks, Podcasts,
   Photos (Video when it exists). This decides the tabs.
4. **Folders:** a name per ticked feature. Defaults: `Music`,
   `Playlists`, `Audiobooks`, `Podcasts`, `Photos`. `Music`,
   `Audiobooks` and `Podcasts` match Android's standard folders.
5. **Playlists:** file type, path style (with a live example line),
   line ending. Defaults that most players accept: `.m3u8`, relative
   paths, UTF-8.
6. **Screen** (if Photos): width and height in pixels, from the player's
   spec sheet.
7. **Instructions** (optional): how to update the library, how to import
   playlists (only when playlists are imported).
8. **Review:** a summary, plus any problems the checker finds; Save waits
   until there are none.

Features also offer **Album covers**. After Features, an **Audio
Formats** page ticks what the player plays: the five formats, all ticked
for a blank player (a copy takes the source's ticks), at least one
required (Review blocks Save otherwise). Unticking a format on a player
a card uses is listed under "At the next sync", and those files are
removed then ("Audio formats per player", #13).

The wizard opens from the player chooser's **Set Up a Custom Player…**
button in the setup sheet, which selects the new player once it's saved, and from a **Custom Players**
section in Settings: the custom players, **New Custom Player…**, and **Edit…** and
**Delete** for the selected one.

The result is saved in `players.json` beside `devices.json`, and can be
edited later. Editing a player used by a card shows what changes at the
next sync on Review, before saving. Deleting one that a card uses isn't
allowed until the card is forgotten.

**Renaming folders (tested 2026-12-27).** The engine finds what it put on a
card by path. After a folder rename, every song is copied again to the new
folder, and the old copies stay on the card, no longer in its record. For
audiobooks, podcasts and photos, the path guard refuses and the whole sync
stops (tested for audiobooks, read in the code for the others). Playlists are
written to the new folder and the old files stay behind; with a new file type,
removing the old file is refused. So while a card uses a custom player, its
folder names and playlist file type are locked, with the reason shown. A way
to move the files was considered and closed as not planned (#393).

The same goes for the built-in players, whose names could change with a new
player list or a new version of the app (#389). `Tests/CardNames.txt` records
each one's hidden folder, folder names and playlist file type, by firmware and
drive, and `CardNamesTests` fails if a recorded name changed or is gone. Put
the old one back. If the change is meant, decide first what happens to cards in
use, then edit that file by hand. New entries are harmless:
`QUEUESYNC_ADD_CARD_NAMES=1 swift test --filter CardNames` adds them, and never
touches a recorded name.

Unasked facts: a blank player reads exFAT and FAT32, allows 255-byte
names, keeps the standard free space, and gets photo copies at twice its
screen. A copy carries its source's unasked facts.

**Safety for custom players** (principle 7):
- No extensions.
- Card-only music is looked for only inside the player's own folders.
- Hidden items, Windows and macOS system folders, and anything QueueSync
  didn't record are never touched, as for every player today.

---

## 10. Saved data

| File | Where | Change |
|---|---|---|
| `devices.json` | Mac | Each card gains `playerID` and `firmwareID`. A card saved without them is a Q2 with its saved `firmware`. Extension state moves into `extensions.<id>`. A schema version is added. Later, an optional `driveID` (§7.1), with no schema bump: none means the player's only or Card drive. |
| Player definitions | App and `players.json` | An optional `storage.drives` (§7.1). Left out for a player with one drive, so existing definitions are unchanged. |
| `players.json` | Mac (new) | Custom player definitions. |
| `manifest.json` | Card | A schema version is added. Sections for content kinds an older app doesn't know are kept when saving. |

Migration happens once, on load, and is covered by tests that load
today's real file shapes.

---

## 11. Wording

Three kinds of text:
1. **Player text:** steps on the player, menu paths, how to connect.
   Lives in the definition, with a general fallback.
2. **App text that names the player:** "Eject, then unplug your
   {player}", "The {player} holds up to {n} playlists". Lives in the
   app, filled from the profile.
3. **App text that names nothing:** most of the app. Says "your player"
   or nothing.

A guard test (`WordingTests`) fails on "Q2", "q2" or "Shanling" in code
(comments left out) outside player definitions and extension code, saved
IDs included. The
sidebar's "On Q2" column becomes "On {short name}" ("On Player" with none
known). Done (#9): the help window lists the user guide's general
chapters, then one page per player (`docs/guide/players/`).

Done (#7): kinds 2 and 3 across the app. Two optional definition fields
carry what was Q2 text in the views: a firmware's
`instructions.missingKindReasons` (why it lacks a kind another firmware
holds) and `howToGetURL` (the "How to Get …" link on that kind's tab, shown
for a firmware QueueSync can't install on that player, #394; in builds that
can't install firmware, for every firmware that has one). It's the firmware's
own page on installing it on that player, never a download.

---

## 12. Where the code assumes the Q2 today (review, 2026-11-30)

A sweep of the code for facts that won't hold for other players. Each row
says where the fact goes.

| # | Where | Q2 assumption | Goes to |
|---|---|---|---|
| 1 | `VolumeInfo.swift` eligibility | Only exFAT or FAT drives are ever offered | §8: safety check always; file system per player |
| 2 | `CardFormat.swift`, `NewDeviceSheet` | One volume on Master Boot Record | `storage` partition advice |
| 3 | `CardConnection.swift` | One USB rule (Ingenic + Linux gadget); `.q2` case | `recognition` signatures; a connection that names the player |
| 4 | `DeviceMonitor.updateConnections` | Skips the layout check when connected "as a Q2" | `storage`: connection hides partition table |
| 5 | `CardOnlyFiles.swift` | Looks for card-only music on the whole card | `storage` scan scope; music folders only by default |
| 6 | `DeviceProfile` reserved items | One shared Q2 and Q2 Pod list | Per firmware, plus a common base (Windows, macOS) |
| 7 | `PathGuard` | Audiobooks, Podcasts, Photos are reserved folders with exceptions, because they're Q2 Pod's own | Managed folders come from the feature blocks |
| 8 | `.q2sync` state folder | Hidden because Linux hides dot-names | `storage` state folder; `.queuesync` on every player (#388) |
| 9 | `FilenameSanitizer` | 100-byte names; FAT plus Linux rules | `storage` name rules ("Device limits in the profile", #5) |
| 10 | `PlaylistWriter`, card settings | Playlists are imported by hand on the player, so "only changed playlists" and "re-import all" exist | `playlists.loading`; those settings only for imported playlists |
| 11 | `PlaylistFormat` | Folder always at the card root (a path relative to the playlist file is a style since "Sync tests for every player", #11) | Relative-to-root style; folder anywhere |
| 12 | `AlbumCovers`, `CoverImage` | `cover.jpg`, 1000 px, baseline JPEG | `albumCovers` block |
| 13 | `PhotoImage`, `PhotoSync` | 750×580, baseline JPEG, 6 MB and 4096 px, 500 and 200 limits, album-folder layout | `photos` block |
| 14 | `Audiobook`, `AudiobookSync` | 2 GB, warning past about 24 h; folder per book; "Q2 Pod only" | `audiobooks` block |
| 15 | `Podcast`, `PodcastSync` | Video episodes filtered out | `podcasts` block (video allowed or not) |
| 16 | `CardScanner.audioExtensions` | One list means both "audio on the card" and "plays on the player" | Two ideas: a fixed list for recognising audio files, and per-player playable formats. Done (#13): `AudioFiles.recognisedExtensions` and `MusicFeature.playableFormats` |
| 17 | `CardLayout.swift:41` | The card file's extension is the source's | One place picks the output format (ready for conversion). Done (#13): `AudioOutputChooser` |
| 18 | `SyncSafety` | 200 MB kept free; Cover Flow's 16 MB | `storage` free space |
| 19 | `KnownDevice` | Q2 Pod fields on every card (firmware version, pending install, dismissed release, playlist import settings) | Extension sections; feature settings |
| 20 | `SyncManifest` | No schema version; an older app drops sections it doesn't know | §10 |
| 21 | `FirmwareKind` | A global enum of the Q2's two firmwares | Firmware IDs inside each player definition; done: `InstallableFirmware`, from each firmware's `firmwareSource` (§5.6) |
| 22 | `AutoSyncController`, `DeviceView`, `FirmwareModel`, `FirmwareUpdateSection` | `firmware == .q2Pod` checks | Feature and extension questions ("Features follow capabilities, not firmware checks", #6) |
| 23 | `AppCommands` | "Back Up Q2 Pod Data" menu items always present (disabled when unavailable) | Shown only when the extension is on |
| 24 | `ConnectQ2View` | Q2 connect steps, "Welcome… Shanling Q2" | `recognition` connect steps; "Connect your player" |
| 25 | `NewDeviceSheet` | "Is this your Shanling Q2?", Q2 firmware picker | §8 |
| 26 | Card-connection text | "Eject, then unplug the Q2" | App text filled from the profile (done, #7) |
| 27 | Sidebar and browsers | "ipod" icon; "On Q2" column | Player icon; "On {short name}" (done, #7) |
| 28 | `SyncSheet.swift:52` | Falls back to the Q2 Pod profile | Always the card's own profile |
| 29 | `UserGuide`, `ProductLinks` | Help chapters and links about the Q2 | General help plus per-player pages (with "HiBy R1 profile", #9; the "How to Get Q2 Pod" link is in the definition, #7) |
| 30 | About 40 view and model files | "the Q2", "Q2's", "Q2 Pod", "Shanling" in sentences (most in `SyncSheet`, `RootView`, `AppKitTableSupport`, `FirmwareUpdateSection`, the `…Marks` files) | §11 (done, #7) |
| 31 | Card identity | Volume UUID only | Tagged card ID (§7) |
| 32 | Path comparison | Case-insensitive, as on FAT and exFAT | `storage` case sensitivity (kept as is for drives today) |

Already general, and staying that way: hidden items (anything starting
with ".") are always left alone, which covers macOS metadata and other
firmwares' hidden folders (`.rockbox`). The manifest records only what
QueueSync wrote, so nothing else is ever removed.

---

## 13. Testing

- **The checker** runs on every built-in definition, and on bad sample
  definitions to prove it catches them.
- **Sync tests run for every player** (done, #11): the sync engine's
  tests run for each built-in profile (`SyncProfiles` takes every firmware
  of every player in `BuiltInPlayers.all`, the bundled
  `BuiltInPlayers.json`), plus three custom ones: music
  only, minimal (music and playlists relative to the playlist file) and
  full (every feature, odd folder names, its own state folder and name
  limit). A suite for a feature runs on the profiles that have it.
- **Migration tests:** today's `devices.json` and `manifest.json` shapes
  load and gain the right player.
- **Round-trip tests:** every definition saves and loads unchanged,
  unknown fields included.
- **Wording guard:** no player names outside definitions and extensions.
- **Drift test** (done, #8): the capability table in docs/COMPATIBILITY.md matches the
  definitions. `CapabilityTableTests` compares that page's marked block
  with `CapabilityTable.markdown(for: BuiltInPlayers.all)`;
  `QUEUESYNC_UPDATE_TABLE=1 swift test --filter CapabilityTable`
  rewrites it.

---

## 14. Order of work

Each step leaves the app working and the Q2 behaving exactly as today.

1. **This design**, reviewed.
2. **Player definitions and per-card player** (rewrites "Device model and
   player per card", #4): the definition format and checker; the Q2 as
   data; cards save player and firmware; schema versions; migration; USB
   signatures per player; eligibility split; the setup sheet asks which
   player.
3. **Device limits in the profile** (#5): every fixed number into
   feature blocks and storage facts.
4. **Features follow capabilities, not firmware checks** (#6): the
   content-kind registry; the tab bar from the profile; extensions;
   `firmware == .q2Pod` checks gone.
5. **Wording names the player, with a guard test** (#7). Done.
6. **New: sync tests for every player**, with sample custom profiles.
   Done (#11).
7. **New: custom player wizard** (#12). Done.
8. **New: audio formats per player** (skip and report), including the
   wizard's audio formats page (#13). Done.
9. **Capability table in the README, with a drift test** (#8). Done
   (now in docs/COMPATIBILITY.md).
10. **New: unknown or modified firmware** (#22): the firmware step for
    every built-in player, ending with "Other or modified firmware…"
    into the wizard (§8.1).
11. **HiBy R1 profile** (#9), the first proof the design works: HiBy's
    own firmware and Sonix (researched in `docs/research/HIBY_R1.md`),
    with the user guide split into general chapters and per-player pages
    (§11). Done.
12. **R1 firmware install** (#68): both R1 firmwares get `firmwareInstall`
    with `hibyOTA` sources; stock 1.6 from a community copy, known by its
    SHA-256; Sonix from its GitHub releases, without update notices. Done
    in code; device check next.

**Recorded as issues for later:** file conversion; video; iPod database
sync; Android over MTP (research); importing and exporting player
definitions; players with several drives (design accepted in §7.1).

---

## 15. Open questions

1. **Built-in definitions: Swift values or bundled JSON files?**
   Decided (#55, 2026-12-02): one bundled JSON file,
   `QueueSync/Core/Players/BuiltInPlayers.json`, of the same `Codable`
   type custom players use, so a built-in player is the same kind of
   data as one a user sets up, and adding one needs no new Swift
   definitions. Shared settings (Rockbox's firmware) are repeated in every
   entry, not shared through a "based on" field (that waits for firmware
   families, #48); `BuiltInPlayerCatalogTests` catches drift, and the
   checker and round-trip tests run over every entry. The reasons behind
   each value moved from code comments to `docs/research/`. Since #168 the
   file is generated from one source file per player (item 5).
2. **Custom player sharing:** a file users can send to each other, in
   the first release or later? Decided (#18, 2026-12-08): build it now,
   for two reasons: **contributions** (an owner gets a custom player
   working, exports it with notes on what they tested, and sends it to the
   catalog repo, §16.7, where it can become a built-in player) and
   **backup** (all custom players in one file). The maintainer's choices: a clash
   with a saved player asks **Keep Both** or **Replace**, like Finder;
   the file is plain `.json` (`kind` `"queuesync.players"`, so it goes
   straight into `contributions/`); the notes live in the file only, not
   in `players.json`; and the catalog repo gets a "Submit a player" issue
   form, so sending one in needs no pull request. Every imported player
   goes through the checker, and Replace follows the edit locks of a
   player a card uses (§9). Code: `CustomPlayerTransfer.swift`.
3. **Folder layout templates:** offer a choice of layouts in the wizard
   (Artist/Album/Track, Album/Track, flat), or keep one layout for now?
   Recommendation: one layout now, stored as a template so more can be
   added.
4. **When a custom player's folder names change** after songs are on the
   card: move the files at the next sync (preview shows it), or ask the
   user to re-sync? Recommendation: move, shown in the preview.
5. **Players that share a platform: one base definition for several
   players?** Decided (2026-12-06): yes, as **family bases merged in at
   generation time**. The HiBy OS players are the first case: an
   "HiBy OS X1000E" base (R2 II, R3 II 2023, R3 Pro Saber, AP80 Pro-X,
   TempoTec V3, Surfans F28) and an "HiBy OS X1600E" base (R1, R3 II
   2025, R3 Pro II, AP80 Pro Max, TempoTec Variations V1 and V3 Blaze),
   both with `playlist_data`, `a:\` paths and `.upt` updates; X1000E
   takes `.m3u` only, X1600E `.m3u8` too. How it works:
   - The source becomes one file per base and one per player; a player
     file names its base and lists only what differs from it.
   - A generator script merges them into `BuiltInPlayers.json`, so the
     app, catalog format v1, custom players and import/export (#18) still
     see only complete, standalone definitions. Nothing at runtime knows
     about bases.
   - The merge reuses the `baseFeatures` patch rules (§5): one way
     overrides work, not two.
   - Tests: the generated file must equal the committed one (catches hand
     edits; `publish-catalog.sh` already runs `swift test`), and the R1,
     the only built-in player in a family today, must come out identical
     to its current entry before it moves onto the X1600E base. The other
     built-in players stay standalone files with no base.
   - CONTRIBUTING (§16.7) gains a line saying a submission can name a
     base.
   **Built (#168, 2026-12-09)**, with three changes agreed with the maintainer:
   - Objects merge **key by key all the way down, feature blocks
     included**, instead of swapping whole blocks as `baseFeatures` does,
     so an override lists only what differs and nothing falls back to a
     default by accident (a `music` block without `playableFormats` would
     mean all five formats). Lists and values replace whole, firmwares
     match by `id`, `null` takes a base value away.
   - Base text can say `{shortName}` and `{fullName}`, filled in from each
     player's identity; a placeholder left over is refused.
   - `make-players` lists the players whose entries changed, so a base
     edit that reaches more players than meant shows at once.
   Which file a fact goes in: a report about one player goes in that
   player's file; a fact goes in the base only with family-wide evidence
   (the maker's platform documentation, or reports from two players), and
   the family's research note says which. A player that turns out not to
   belong is written out in full again. One level only: a base can't name
   a base.
   The first base is `hiby-os-x1600e`: the R1, R3 II (2025) and R3 Pro II
   are on it, and it holds only what all three share
   (docs/research/HIBY_R2_R3_II.md › "The X1600E family base"). Their
   generated entries are unchanged, byte for byte.
   Where: `PlayerDefinitions/` (`catalog.json` with `catalogVersion`,
   `schemaVersion` and the order; `players/<id>.json`; `bases/<name>.json`),
   merged by `Tools/PlayerSources` and written by `swift run make-players`
   (a package executable, as `Scripts/` is the maintainer's). `PlayerSourcesTests`
   checks the committed file is exactly what the sources make.
   Rejected: bases resolved by the app at runtime (a new runtime concept,
   and exported definitions would no longer stand alone), and writing
   every definition out in full (13+ copies of the same rules, free to
   drift; the reason `baseFeatures` exists). This replaces item 1's
   "repeated in every entry" for platform-wide facts; a "based on" field
   for *firmware* families is still #48. Built with the definitions work
   (step 3 of the maintainer's priorities list).
6. **Budget MP3 players (#77): one shared definition, or none?**
   Decided (2026-12-07): a **"Budget MP3 (Actions)" family base** (item 5's
   mechanism) with named players on it: AiMoonsa B27, AGPTEK M3 and
   Ruizu X02 to start. People look for their model by name, these sell
   under many brands, and each new one is a few lines on the base.
   - The base holds the shared facts from
     `docs/research/BUDGET_MP3_PLAYERS.md`: USB drive, files ordered by
     name, no M3U, library refreshed on the player, and only the formats
     every model plays that Apple's apps can give or QueueSync can make
     (MP3, FLAC, WAV; WMA isn't either). M4A is not on the list, so AAC
     and Apple Lossless songs show as needing conversion rather than
     being copied unplayable.
   - Their AAC and ALAC songs become **MP3 at 256 kbps** until the user
     picks another format (MP3 as a target, #130, built with LAME as a
     separate library), so small players get small files; FLAC (#129) is
     in the same menu.
   - **Built** (#77, 2026-12-09): `PlayerDefinitions/bases/budget-mp3-actions.json`
     under `aimoonsa.b27`, `agptek.m3` and `ruizu.x02`, chosen in the setup
     window (no USB IDs known), the card only. No sample rate or bit depth
     limit: only the AGPTEK A02's manual states one (48 kHz), the A02
     isn't on the base, and the base rule needs two players or the
     platform's documentation. A proven owner report outweighs the
     manuals (DEVICE_CHECKS §24).
   - Players whose chip no source names (Mymahdi) stay out. The B27's chip
     is unconfirmed but its formats and menus match; it goes on the base
     and comes off if a device check says otherwise.
   Built with the definitions work (step 3 of the maintainer's priorities list).
7. **Android players (#69): one generic definition, or one per maker?**
   Decided (2026-12-07): an **"Android (card reader)" family base**
   (item 5's mechanism), **one player per maker** on it, and a generic
   **"Other Android player"** entry that is the base on its own.
   - The base holds what `docs/research/ANDROID_GENERAL.md` says is true
     on any Android card: music under `Music/`, relative UTF-8 `.m3u`,
     `cover.jpg` plus embedded art, never a `.nomedia` file, hands off
     `Android/`, `LOST.DIR/` and the ringtone and alarm folders, and
     card-reader-only setup (no Android player mounts as a drive).
   - Maker players: FiiO (#131), HiBy (#132), Shanling (#133), Sony
     (#134), iBasso (#135), Astell & Kern (#136), Cayin (#137). Each lists
     only what its research note says differs, such as FiiO's root-level
     playlists imported by hand and its "NO NAME" volume, Sony's podcasts
     and audiobooks off until checked, HiBy's scan filter.
   - "Other Android player" covers the budget rebadges (#138: AGPTEK T08X,
     Mechen X55, Ruizu Android) and anything unlisted.
   - Per maker, not per model: models within a maker differ little (FiiO:
     card slot count and Android version), and a card can't name the
     model anyway (no USB IDs; only `Android/` and the standard folders),
     so the owner picks from a list either way. A model that a device
     check shows really differs gets its own entry on its maker's entry.
   - Recognition says only "Android card"; QueueSync then asks the maker.
   - HiBy OS players (R1, Surfans F28 and the rest) are not Android and
     stay on the item 5 bases.
   - **Built so far** (2026-12-10): the `android-card-reader` base,
     `android.other`, `fiio.android` (#131), `hiby.android` (#132), `sony.android` (#134),
     `shanling.android` (#133), `ibasso.android` (#135),
     `astellkern.android` (#136), `cayin.android` (#137) and
     `innioasis.g3` (#138). Recognizing "Android card"
     from its folders isn't built: the setup window asks before macOS
     grants access to the card. The base plays MP3, AAC, FLAC and WAV;
     Apple Lossless and AIFF are per maker.
   Rejected: one generic definition only (hides real maker differences, or
   shows every owner every maker's warnings), and one definition per model
   (dozens of near-copies nobody can tell apart from the card).
   Built with the definitions work (step 3 of the maintainer's priorities list).
8. **Players that play in write order: copy songs in play order?**
   Some players ignore names and play files, folders or both in the order
   they were written to the card. Decided (2026-12-07): **record the rule,
   build the handling only once a device check proves it's needed.**
   - Of the players found, only the **Shokz OpenSwim Pro / OpenSwim**
     (#140) is popular enough to matter, and its write-order evidence is
     from the older OpenSwim; on the Pro it's unknown, and the Shokz app
     (5.6+) can now set the order itself.
   - A definition can say how the player orders things: by name (the
     default and every player today), write order for files, or write
     order for folders. It's a data field only for now, and not built
     yet: when the OpenSwim Pro was defined (2026-12-14), the maintainer
     chose to leave its order unrecorded until a device check shows it
     (DEVICE_CHECKS §34). The older OpenSwim is discontinued and left out.
   - Folder rewrites (a folder that changes is rewritten whole, in track
     order) and a "Rewrite card in play order" action get built only if a
     device check shows an OpenSwim Pro plays in write order. That check
     also finds how macOS's FAT driver reuses freed folder slots.
   - The **Mechen M30** (#38) orders files by name but folders by write
     order: its Help page says new albums show up last. Defined
     2026-12-14: its popularity checked out as borderline (still sold,
     named in 2025–26 buyer's guides, little forum talk), and the
     maintainer chose to add it; its folder order isn't recorded, as for
     the OpenSwim Pro.
   - Dropped as below the bar, still usable as custom players: the
     **Zishan Z3 / Z4** (#41: niche, old, firmware links dead) and the
     **Luxury & Precision P6 Pro** (in #42: a $3,899 player from 2020).
   Rejected: rewriting the whole card on every sync (slow, wears the card)
   and sorting FAT folder entries in place as FATSorter does (needs raw
   disk access).
9. **Players that only sync through a card reader: include them?**
   Decided (2026-12-07): **yes, under the same popularity bar as any
   other player**, marked by a **"card reader only"** field in the
   definition. Every Android player (item 7) is one, so skipping them
   would rule out all of Android.
   - The connection stays **drive** (§7): a card in a reader is a mounted
     volume, so the existing writer handles it. No new connection kind.
   - The field changes what the owner sees, not how sync works: connect
     and setup wording says to take the microSD card out of the player and
     put it in a card reader, not to plug in the player; it never expects
     USB IDs or a cable; Help says the player's built-in storage can't be
     reached, so music goes on the card only.
   - Recognising the card by its layout (for Android, `Android/` plus the
     standard folders) was planned but isn't built: the owner chooses the
     player by hand in the setup sheet the first time. When the Victor
     Reader Stream 3 was defined (2026-12-14), the maintainer chose to
     keep choosing by hand rather than add layout matching for its `$VR`
     folders.
   - The Android base is the first user, so the field is built with the
     definitions work (step 3 of the maintainer's priorities list). The
     Victor Reader Stream 3 (MTP over USB) is the first player outside
     Android to use it.
   Rejected: skipping card-reader-only players.

---

## 16. The fetchable catalog (#50)

**Status:** planned 2026-12-04; hosting and §16.10 decided by the maintainer,
and the domain is set up (Cloudflare record and GitHub domain
verification done 2026-12-04). Steps 1 (the format), 2 (selection,
`CatalogSelection` and `ActivePlayerCatalog`) and 3 (signing,
`CatalogSignature` and `Scripts/catalog-key.swift`) and 4 (downloading,
`CatalogDownloader` and `CatalogUpdateModel` behind CATALOG_UPDATE) are
built, and the key was made 2026-12-04. Step 5 is done:
`Scripts/publish-catalog.sh`, and the public repo
`PaleoLabs/queuesync-players` (created 2026-12-04, Pages on `main` at
the root, custom domain, HTTPS enforced). Step 6 is done: catalog 2
was published 2026-12-04 and a Debug build bundling catalog 1 showed
"Player list updated December 4, 2026". To test a publish on this Mac,
build (⌘B) before bumping, then Run Without Building (⌃⌘R); a failed
check waits a day, so delete `Catalog State.json` in the app's container
(`~/Library/Containers/…/Application Support/QueueSync/Catalog/`) to
check again at once.

New and corrected players reach people without an app release: the app
downloads a signed copy of the built-in catalog and uses it in place of
the one it shipped with, when it's newer and passes every check.

**What it is not:** protection. The catalog is plain JSON inside every
copy of the app (Show Package Contents) and in Application Support once
downloaded. Nothing here tries to hide it. Signing is about integrity:
the app only uses a catalog the maintainer published.

### 16.1 Hosting

- **Repo:** a separate **public** repo, `PaleoLabs/queuesync-players`,
  holding only the published catalog, its README, CONTRIBUTING, LICENSE
  and contributed definitions. The app's repo stays private. Its commits
  use the maintainer's GitHub no-reply address (set in that clone only), so their
  email isn't public.
- **Served by GitHub Pages** from that repo (branch `main`, root), with a
  `CNAME` file and `.nojekyll`.
- **Address the app uses:**
  `https://queuesync.emediadesigns.com/players/v1/catalog.json` and
  `…/catalog.json.sig`. `queuesync.emediadesigns.com` is a Cloudflare DNS
  record (`CNAME queuesync → paleolabs.github.io`, DNS only, grey cloud),
  with the domain verified in the PaleoLabs GitHub Pages settings (TXT
  record). Only that record moves if hosting ever changes; installed apps
  don't notice. `v1` is the address's version, not the file's
  `schemaVersion`: a schema-2 catalog (§16.2) is published at `v1/`,
  because older apps read its `schemaVersion` and skip it cleanly. A new
  address (`v2/`, with `v1/` still served) is only for a change older
  apps couldn't even skip.
- **GitHub's rules:** Pages bars sites "primarily directed at" commercial
  transactions or SaaS; a public data file an app reads isn't that. Soft
  limits: 100 GB/month, 1 GB site. At ~60 KB, fetched at most daily and
  only when changed (§16.5), use stays far below.
- **Later, if QueueSync is open-sourced:** merge the catalog repo into
  QueueSync with its history, move Pages there, keep the same address.

### 16.2 The file

The published file is the whole built-in catalog, the same shape as
`BuiltInPlayers.json`, with two new top-level fields:

```json
{
  "schemaVersion" : 2,
  "catalogVersion" : 7,
  "players" : [ … ]
}
```

- `catalogVersion`: a whole number that only goes up. The bundled
  `BuiltInPlayers.json` gets one too (starting at 1); every publish bumps
  it in QueueSync's repo first, so the next app release ships the same
  number or higher.
- Per player, two new optional fields:
  - `minimumAppVersion` ("0.6"): an older app ignores this entry (and
    keeps its bundled entry for the same ID, if any). For a player that
    needs code the app doesn't have yet.
  - `retired` (true): hidden from the setup lists, but cards already set
    up with it keep working. (Built: left out of the "Your player:"
    menus unless a card is set up with it; recognised by USB only when no
    current player (catch-alls included) matches, so a set-up card keeps
    its connection details while a replacement entry wins for new cards;
    the setup window never starts on it for a new drive. Decided by the
    maintainer 2026-12-04. Both fields are written only when set, and
    the checker refuses a version that isn't "0.6"-style and either field
    on a custom player.) Players and firmwares are never deleted
    from the catalog, and IDs never change (a rename changes names only),
    so a card can always find its player.

Whole players, not patches: an entry replaces the built-in entry with the
same ID. Unknown fields are kept (`UnknownFields`), so a newer catalog
loads in an older app.

`schemaVersion` (#68, step 6):

- **1:** the app reads `players` as one list, so a single entry it can't
  decode (a new value it doesn't know, such as an R1 `firmwareSource`
  with `"format": "hibyOTA"`) makes the whole catalog unreadable.
- **2:** the app reads a downloaded catalog entry by entry
  (`BuiltInPlayerCatalog.decodeDownload`). An entry it can't decode costs
  only that entry: the bundled entry with the same ID is used instead
  (§16.4, rule 2). The bundled `BuiltInPlayers.json` is still read
  strictly, so a mistake in it fails the tests.
- A catalog that a schema-1 app couldn't read goes out as schema 2, so
  those apps skip it (`downloadNewerSchema`) and keep the catalog they
  have. The first is the one with the R1's firmware sources: bundled as
  `catalogVersion` 3, with the R1's `minimumAppVersion` "0.6" (the release
  that installs R1 firmware), not yet published.

### 16.3 Signing

- **Ed25519** with CryptoKit (`Curve25519.Signing`); `catalog.json.sig`
  is the base64 signature of `catalog.json`'s exact bytes.
- **Public keys in the app:** a list of two (current and next), so the
  key can be changed without a gap.
- **Private key:** made by a script on the maintainer's Mac and kept in the login
  Keychain (generic password, service
  `com.emediadesigns.QueueSync.catalog-signing`), with a backup copy in
  1Password. Never in either repo.
- **Scripts (QueueSync repo):** `Scripts/catalog-key.swift` makes a key
  pair, stores the private key and prints the public key to paste into
  the app; `Scripts/publish-catalog.sh` (below) signs.

### 16.4 Choosing the catalog to use

At launch, and after each download, the app picks its built-in players
from the bundled catalog and the cached download (pure logic, fully
tested):

1. The cached download counts only if its signature verifies against a
   built-in key, it decodes, its `schemaVersion` is one this app reads,
   and its `catalogVersion` is higher than the bundled one.
2. Then entry by entry: an entry is used if the app is at least its
   `minimumAppVersion` and `PlayerDefinitionChecker` finds no problem;
   otherwise the bundled entry with that ID is used, or none. An entry
   the app can't decode at all (schema 2) is handled the same way, by its
   `id` if that much reads; one with no readable `id` is left out. Each
   left-out entry is logged.
3. **Extensions stay code-only:** a downloaded firmware keeps only the
   extensions the bundled definition of the same player and firmware
   already has. A new player or firmware from the catalog has none.
   (Its data, such as `firmwareSource`, can still be corrected.)
4. A bundled player the download lacks stays (from the bundle).
5. Order: the download's order, then any bundled-only players.

The result replaces `BuiltInPlayers.all` as the source of the built-in
players: `PlayerCatalog.withCustom`, `InstallableFirmware` and
`FirmwareWording` read the active list instead. Custom players still
can't take a built-in ID.

### 16.5 Downloading

- **Build flag `CATALOG_UPDATE`**, set in the direct download (Debug,
  Release) and by `swift test`. The network entitlement stays while any
  of `FIRMWARE_INSTALL`, `UPDATE_CHECK`, `CATALOG_UPDATE` is on.
- **When:** at launch if the last check was over 24 hours ago, then once
  a day while running. No retries in between.
- **How:** `If-None-Match` with the saved ETag; a 304 changes nothing. On
  a 200, fetch the `.sig`, verify, decode, check (§16.4); only then save
  both to `Application Support/QueueSync/Catalog/` (replacing the last
  good copy) and apply. Any failure keeps the last good copy, logs it,
  and shows nothing to the user.
- **Applying:** through `DeviceMonitor.refreshCatalog()`, the path a
  custom player edit already uses: the connected card's profile is
  re-read, and a sync already running keeps the profile it started with.
- **Telling the user (#384):** a list just put to use gets a notification if it
  adds players, and another if it adds audiobooks, podcasts or photos to a player
  with a card set up on this Mac, on that card's firmware and drive, unless the
  kind is already turned on for the card (`PlayerListNews`). The kind stays off
  until the user turns it on. No other change to a player is announced. Never for
  the first list after installing, for the saved list at launch, or twice for one
  `catalogVersion`, and only if macOS already allows notifications.
- **Settings:** a "Get support for new players automatically" toggle (on by
  default), with text saying what the list is and that it's on GitHub
  (people know GitHub, not the address), and a line saying which catalog is in use ("List updated 4 December 2026."), placed and styled like the existing update
  check rows in App Settings. No new UI pattern.

### 16.6 Publishing

`Scripts/publish-catalog.sh`, run by the maintainer:

1. Refuses unless QueueSync's repo is clean and `swift test` passed on
   this commit. That includes `CardNamesTests`, so a list that would strand
   cards in use isn't published (§9, "Renaming folders").
2. Checks `BuiltInPlayers.json`'s `catalogVersion` is higher than the
   live one (fetched from the address).
3. Copies it to `players/v1/catalog.json` in a local clone of
   `queuesync-players`, signs it with the Keychain key, verifies the
   signature with the public key, commits and pushes. Pages deploys.
4. Fetches the live file back and compares.

As built: it runs `swift test` itself and refuses unless this repo's
commit is pushed, `catalogVersion` is above 1 (what apps ship with
first) and above both the live and the clone's, and the Keychain key's
signature verifies with the key in `CatalogSignature.swift`. A 404 for
the live file counts as "none yet" only if the clone has no catalog
either. The clone is `../queuesync-players` (or `PLAYERS_REPO`), cloned
if missing; the commit there names the QueueSync commit. It then waits
up to 10 minutes for both live files to match byte for byte.
`--dry-run` does every check and the signing without copying or
pushing.

The source of truth stays in QueueSync: `PlayerDefinitions/`, from which
`BuiltInPlayers.json` is generated (#168, §15 item 5), with the reasons in
`docs/research/` and the tests over every entry. The script publishes the
committed `BuiltInPlayers.json`; the tests it runs fail if that file isn't
what `PlayerDefinitions/` makes. The public
`catalog.json` is generated: never edited by hand or by a PR.

### 16.7 Contributions

- Contributors add one definition as a file under `contributions/` (an
  export from Settings › Custom Players, #18, whose `notes` say what
  they tested and on which firmware, or JSON by hand), or attach the
  exported file to a "Submit a player" issue, which needs no pull
  request.
- CONTRIBUTING says a submission may be added to QueueSync and to the
  list, both under the GPL-3.0, and asks people to send only what they
  checked themselves.
- A submission can say which listed player it's like (same maker
  platform or chip); it may then go on that family's base (§15 item 5).
- The maintainer reviews; accepted facts go into the player's file in QueueSync's
  `PlayerDefinitions/` with research notes, credited: their tested
  features use the existing `featureFacts` kind `userReports` (🔶 until
  checked on a device here), and the contributor goes in `sources`. The PR is then merged
  for the record, and the next publish ships it.

### 16.8 Tests

- Signature: good, tampered byte, wrong key, second key, missing or
  malformed `.sig` (a test key pair made in the test).
- Selection (§16.4): every rule, including rollback (lower
  `catalogVersion`), unreadable schema, an entry too new, a checker
  failure falling back to the bundled entry, extensions stripped, a
  bundled-only player kept, `retired` hidden from setup but resolving
  for a saved card.
- Download: a stubbed URL loader for 200, 304, network error, bad
  signature; the cache is untouched on failure.
- The bundled `BuiltInPlayers.json` has a `catalogVersion`; the existing
  round-trip and checker tests keep running over every entry.

### 16.9 Order of work

1. **Format:** `catalogVersion`, `minimumAppVersion`, `retired`;
   checker rules; setup lists skip retired players.
2. **Selection** (§16.4) as pure logic, and `BuiltInPlayers.all`
   replaced by the active list.
3. **Signing:** verification in the app (two key slots; the first holds
   the key made 2026-12-04), `Scripts/catalog-key.swift`.
4. **Downloading** behind `CATALOG_UPDATE`, the cache, applying, the
   settings rows and the entitlement.
5. **Publishing:** `Scripts/publish-catalog.sh`; the public repo with
   README, CONTRIBUTING, LICENSE, `CNAME`, `.nojekyll`, `contributions/`.
6. **Live check:** first publish, the app picks it up; docs; close #50.

The maintainer's steps at the Mac: the Cloudflare DNS and GitHub domain
verification (any time); running `catalog-key.swift` (step 3); OK to
create the public repo (step 5); a check of the app picking up a
published catalog (step 6).

### 16.10 Decided (2026-12-04)

**Changed 2026-12-23:** the published catalog and contributions are now
under the GPL-3.0, like QueueSync. The choice below was made when
QueueSync was going to be closed source.

The maintainer chose: contributions are CC0 (1; the compiled catalog is all rights reserved,
as recommended: it deters copying the list wholesale and can be relaxed
later, never tightened); and the public repo accepts
contributions from the start (2). The questions as they were put:

1. **The published catalog's licence:** the contributions are CC0
   going in; the catalog as a whole could be "all rights reserved" (a
   deterrent only), CC BY (reuse with credit) or CC0. Recommendation:
   all rights reserved for the compiled catalog, CC0 for contributions.
2. **Contributions at all,** or the public repo as a read-only mirror
   for now. Recommendation: accept them (§16.7).
