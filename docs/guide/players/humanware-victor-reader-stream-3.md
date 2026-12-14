# HumanWare Victor Reader Stream 3

QueueSync knows the **HumanWare Victor Reader Stream 3** talking book
player on HumanWare's own firmware. It syncs **music** (MP3, AAC, FLAC and
WAV), **playlists**, **audiobooks** and **podcasts** to the Stream 3's
**SD card**, in a card reader. The Stream 3 speaks and has no screen, so
there are no covers or photos.

The older Stream 2 isn't on the list.

What QueueSync knows comes from HumanWare's user guide and FAQ, not yet
from a real Stream 3. If something here is wrong on yours, please say so on
the player list's page on GitHub, with what you saw: a real player's report
counts for more than a manual.

---

## Before you start

Over its USB-C cable the Stream 3 uses MTP, which a Mac can't open as a
drive, so QueueSync syncs its **SD card in a card reader**. It can't reach
the Stream 3's internal memory: your music goes on the card.

QueueSync can't recognize the card when you put it in, so the first time,
click **Set Up…** next to the card in the sidebar and choose **HumanWare
Victor Reader Stream 3** under **Player**.

HumanWare lists **MP3**, **AAC** (.m4a and .m4b), **FLAC** and **WAV**,
among others, but not Apple Lossless or AIFF. Songs it can't play aren't
copied; the Music tab lists them under **can't be synced**. Turn on
**Convert songs the Stream 3 can't play** (its **General** tab) to send
them as FLAC instead.

---

## Where things go

The Stream 3 sorts what's on the card into bookshelves, each in its own
`$VR` folder. QueueSync uses three of them:

- **Music** in **$VRMusic**, one folder per artist and album. The whole
  folder is the Stream 3's **All Music** book.
- **Audiobooks** in **$VROtherBooks** (the **Other Books** bookshelf), one
  folder per book. The Stream 3 keeps your place and bookmarks in each
  book.
- **Podcasts** in **$VRPodcasts** (the **Saved Podcasts** bookshelf), one
  folder per show. Each episode is its own book, with its own place.

QueueSync never changes your other bookshelves (**$VRDTB**, **$VRText**,
**$VRNotes**, **$VRAudible**, audio bookmarks) or the card's voice label.

---

## Play order

HumanWare says folders and files at the same level always play in
alphabetical order. QueueSync starts song names with their track number
("01 Title") and episode names with their date, so albums play in track
order and shows from oldest to newest.

---

## Playlists

QueueSync writes `.m3u` files in the top of **$VRMusic**, where the Stream 3
looks for playlists, with paths relative to that folder. Each playlist is a
music book: move between them with the **4** and **6** keys on the Music
bookshelf.

Playlists are untested on the Stream 3: HumanWare's guide says a playlist
is a text file but doesn't name the format, and only its Stream 2 guide
says M3U.

---

## Connect your player

1. Turn off your Stream 3 and take out its SD card.
2. Put the card in a card reader connected to your Mac.
3. The first time, choose **HumanWare Victor Reader Stream 3** in the setup
   window (see [Before you start](#before-you-start)).
4. When you're done, eject the card before you put it back in your
   Stream 3.

QueueSync never changes anything outside **$VRMusic**, **$VROtherBooks**,
**$VRPodcasts** and its own **.queuesync** folder; leave that folder, it's
how QueueSync knows what it put there.

---

## Update the library on your player

Put the card back in your Stream 3. It scans the card when the card goes
in; a big card with many files can take a while. HumanWare says names
longer than 512 characters, counting their folders, are skipped.

---

## Card format

QueueSync never erases or formats a card. If it says the card is in a
format the Stream 3 can't read, this is what to do.

**The maker's way.** HumanWare says the Stream 3 reads exFAT cards, so a
new card doesn't need formatting, and takes SD cards up to 1 TB. If your
card still can't be read, see HumanWare's
[Stream 3 support page](https://www.humanware.com/support/victor_reader_stream_3/)
or contact HumanWare support.
