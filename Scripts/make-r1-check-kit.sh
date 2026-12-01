#!/bin/bash
# Builds the HiBy R1 device-check kit: build/R1-device-check/card/ mirrors the
# card root (copy its folders onto the card), later/ holds the changed playlist
# for the re-import test. See docs/research/HIBY_R1.md, "Device checklist".
# Usage: Scripts/make-r1-check-kit.sh (from anywhere; macOS only).
set -euo pipefail
TAG="$(cd "$(dirname "$0")" && pwd)/tag-audio.swift"
OUT="$(cd "$(dirname "$0")/.." && pwd)/build/R1-device-check"
mkdir -p "$OUT"
cd "$OUT"
rm -rf card later work
mkdir -p work card/playlist_data later

ALBUM_DIR="card/Music/QueueSync Test/R1 Check"
BOOK_DIR="card/Audiobooks/QueueSync Test Book"
SHOW_DIR="card/Podcast/QueueSync Test Show"
mkdir -p "$ALBUM_DIR" "$BOOK_DIR" "$SHOW_DIR"

SONG1="01 ALAC Tone.m4a"
SONG2="02 AAC Tone.m4a"
SONG3="03 Café Crème – Señor Müller’s très longue chanson au nom vraiment interminable.m4a"

# 15-second tones, each a different pitch so they're easy to tell apart.
python3 -I - <<'EOF'
import wave, struct, math
for name, hz, secs in [("t1",440,15),("t2",554,15),("t3",659,15),("t4",330,60),("t5",392,30)]:
    w = wave.open(f"work/{name}.wav", "wb")
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", s, s) for s in
        (int(8000 * math.sin(2 * math.pi * hz * i / 44100)) for i in range(44100 * secs))))
    w.close()
# 500x500 cover: a blue-to-orange gradient with a white cross, as a BMP for sips.
W = H = 500
rows = []
for y in range(H - 1, -1, -1):
    row = bytearray()
    for x in range(W):
        if abs(x - 250) < 12 or abs(y - 250) < 12:
            b, g, r = 255, 255, 255
        else:
            t = (x + y) / 998
            r, g, b = int(30 + 225 * t), int(80 + 70 * t), int(200 - 170 * t)
        row += bytes((b, g, r))
    rows.append(bytes(row))
data = b"".join(rows)
hdr = b"BM" + struct.pack("<IHHI", 54 + len(data), 0, 0, 54)
info = struct.pack("<IiiHHIIiiII", 40, W, H, 1, 24, 0, len(data), 2835, 2835, 0, 0)
open("work/cover.bmp", "wb").write(hdr + info + data)
EOF

afconvert -f m4af -d alac work/t1.wav work/t1.m4a
afconvert -f m4af -d aac -b 192000 work/t2.wav work/t2.m4a
afconvert -f m4af -d aac -b 192000 work/t3.wav work/t3.m4a
afconvert -f m4af -d aac -b 64000 work/t4.wav work/t4.m4a
afconvert -f m4af -d aac -b 64000 work/t5.wav work/t5.m4a

swift "$TAG" work/t1.m4a "$ALBUM_DIR/$SONG1" "ALAC Tone" "QueueSync Test" "R1 Check"
swift "$TAG" work/t2.m4a "$ALBUM_DIR/$SONG2" "AAC Tone" "QueueSync Test" "R1 Check"
swift "$TAG" work/t3.m4a "$ALBUM_DIR/$SONG3" "Café Crème – Señor Müller’s très longue chanson au nom vraiment interminable" "QueueSync Test" "R1 Check"
swift "$TAG" work/t4.m4a "work/book.m4a" "QueueSync Test Book" "QueueSync Test" "QueueSync Test Book"
mv work/book.m4a "$BOOK_DIR/QueueSync Test Book.m4b"
swift "$TAG" work/t5.m4a "$SHOW_DIR/2026-12-01 Test Episode.m4a" "Test Episode" "QueueSync Test Show" "QueueSync Test Show"

# The export above names files in decomposed Unicode (NFD); QueueSync and the
# playlists use composed (NFC), so rename to match.
python3 -I -c 'import os,sys,unicodedata as u
d=sys.argv[1]
for n in os.listdir(d): os.rename(os.path.join(d,n), os.path.join(d,u.normalize("NFC",n)))' "$ALBUM_DIR"

sips -s format jpeg -s formatOptions 85 work/cover.bmp --out "$ALBUM_DIR/cover.jpg" >/dev/null

# Playlists, each listing the album's songs in the same order.
python3 -I - "$SONG1" "$SONG2" "$SONG3" <<'EOF'
import sys
songs = sys.argv[1:]
lengths = [15, 15, 15]
titles = ["QueueSync Test - ALAC Tone", "QueueSync Test - AAC Tone",
          "QueueSync Test - Café Crème – Señor Müller’s très longue chanson au nom vraiment interminable"]
rel_bs = [r"..\Music\QueueSync Test\R1 Check" + "\\" + s for s in songs]
rel_fs = ["../Music/QueueSync Test/R1 Check/" + s for s in songs]
drive = [r"a:\Music\QueueSync Test\R1 Check" + "\\" + s for s in songs]

def write(path, paths, bom, eol, extinf=True, count=None):
    paths = paths[:count] if count else paths
    lines = ["#EXTM3U"] if extinf else []
    for i, p in enumerate(paths):
        if extinf:
            lines.append(f"#EXTINF:{lengths[i]},{titles[i]}")
        lines.append(p)
    text = eol.join(lines) + eol
    open(path, "wb").write(("\ufeff" if bom else "").encode() + text.encode("utf-8"))

d = "card/playlist_data/"
write(d + "R1 A relative backslash BOM CRLF.m3u", rel_bs, True, "\r\n")
write(d + "R1 B relative slash LF.m3u", rel_fs, False, "\n")
write(d + "R1 C drive letter.m3u", drive, True, "\r\n")
write(d + "R1 D no EXTINF.m3u", rel_bs, True, "\r\n", extinf=False)
write(d + "R1 E m3u8 extension.m3u8", rel_bs, True, "\r\n")
# Re-import test: playlist A with only the first two songs.
write("later/R1 A relative backslash BOM CRLF.m3u", rel_bs, True, "\r\n", count=2)
EOF

rm -rf work
echo "Kit ready:"
find card later -type f | sort
afinfo "$ALBUM_DIR/$SONG1" | grep -i 'data format'
afinfo "$ALBUM_DIR/$SONG2" | grep -i 'data format'
