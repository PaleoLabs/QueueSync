# Lotoo PAW 6000

QueueSync knows Lotoo's **PAW 6000** on Lotoo's own firmware. It syncs
**music** (MP3, AAC, FLAC and WAV) and **album covers** inside your songs
to the PAW 6000's **microSD card**. The PAW 6000 has no built-in memory.
Playlists, audiobooks, podcasts and photos aren't synced.

Lotoo's touch players with a full-size SD card (PAW GT2, Gold Touch, Gold
Touch Titanium and Mjolnir) have their own page:
[Lotoo PAW GT2](lotoo-paw-gt2.md). The PAW Pico has one too:
[Lotoo PAW Pico](lotoo-paw-pico.md).

What QueueSync knows comes from Lotoo's manuals and reviews, not yet from a
real PAW 6000. If something here is wrong on yours, please say so on the
player list's page on GitHub, with what you saw: a real player's report
counts for more than a manual.

---

## Before you start

QueueSync can't recognize the PAW 6000 when you connect it, so the first
time, choose **Lotoo PAW 6000** under **Player** in the setup window.

Lotoo's manuals for its touch players list **MP3**, **AAC** (M4A),
**FLAC** and **WAV** (and APE, Ogg and DSD), not Apple Lossless or AIFF.
Songs it can't play aren't copied; the Music tab lists them under **can't
be synced**. Turn on **Convert songs the PAW 6000 can't play** (its
**General** tab) to send them as FLAC instead.

Lotoo's manual describes only playlists you make on the player, so
QueueSync doesn't sync playlist files. It describes no audiobook or podcast
section and no picture viewer.

The card can be microSD up to 2 TB (Lotoo).

---

## Album art

With **Add covers** on (the PAW 6000's **General** tab), QueueSync puts
the album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each song that has no art of its own. The PAW 6000 shows it on the playback
screen. Lotoo doesn't give a size limit. Songs with their own art are
copied as they are, and your Mac's files never change.

---

## Connect your player

1. Put the microSD card in your PAW 6000 before you connect it: it has no
   built-in memory.
2. Connect the PAW 6000 to your Mac with its USB-C cable and choose
   **Storage** on its screen. It can't change mode until you unplug it.
3. Your Mac shows the card as a drive named after the card.
4. When you're done, eject the card before you unplug the PAW 6000.

You can also put the card in a card reader. Turn the PAW 6000 off before
you take the card out.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music** and its own **.queuesync** folder;
leave that folder, it's how QueueSync knows what it put there. It never
touches **UPGRADE**, where Lotoo's firmware updates go.

---

## Update the library on your player

Eject the card and unplug the PAW 6000 when QueueSync is done. Lotoo says
to update the player's music database after changing music on the card, or
songs removed from the card break its playlists. Taking the card out and
putting it back in also updates it. **Folders** on the player shows the
card straight away, without waiting for the database.

---

## Card format

QueueSync never erases or formats your card. If QueueSync says it's in a
format the PAW 6000 can't read, this is how to fix it.

**Formatting erases everything on it.** Copy anything you want to keep off
it first.

**The maker's way.** Lotoo's manual says to format a card in the player:
the PAW 6000 offers to format a card it can't read, and its settings have
**Formatting TF**.
