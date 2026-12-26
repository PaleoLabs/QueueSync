# LAME in QueueSync

The MP3 encoder for "MP3 as a conversion target" (#130). macOS can read
MP3 but has no MP3 encoder apps can use.

- **Version:** LAME 3.100 (the latest release, October 2017).
- **Source:** https://sourceforge.net/projects/lame/files/lame/3.100/lame-3.100.tar.gz
- **SHA-256:** `ddfe36cab873794038ae2c1210557ad34857a4b6bdc515785d1da9e175b1da1e`
- **Licence:** LGPL 2 or later (`COPYING`, `LICENSE`). QueueSync links it
  as a separate, replaceable framework (`LAME.framework` in the app's
  `Contents/Frameworks`), and its source is here, unchanged.

## What's here

Only the encoder library, unchanged from the release:

- `include/lame.h`: the public API.
- `libmp3lame/`: every `.c` and `.h` the release's `libmp3lame` builds,
  plus `vector/lame_intrin.h`. Left out: `vector/xmm_quantize_sub.c`
  (x86 SSE only), the `i386/` assembly, the frontend, the decoder
  (`mpglib`) and the build files.
- `module.modulemap`: the app framework's module map (`import LAME`).
  Not an umbrella header: one named `LAME.h` is the same file as
  `lame.h` on a case-insensitive disk.
- `config.h`: made on an M1 Mac by
  `./configure --disable-frontend --disable-decoder --disable-shared --enable-static`.
  QueueSync is built for Apple silicon only. The file holds nothing
  specific to arm64, so an Intel build could use it too (without the SSE
  speed-up).

## Built by

- The app: the `LAME` framework target in `QueueSync.xcodeproj`.
- The tests: the `LAME` C target in `Package.swift`.

Both compile with `HAVE_CONFIG_H` and this folder on the header path.
To update LAME: replace these files from a new release, make
`config.h` again with the same command, and update this note.
