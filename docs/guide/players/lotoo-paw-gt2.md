# Lotoo PAW GT2

QueueSync knows Lotoo's **PAW GT2** (Gold Touch 2) on Lotoo's own
firmware, and the touch players that share its system and its full-size
**SD card**: the **PAW Gold Touch**, the **Gold Touch Titanium** and the
**Mjolnir**. Choose **Lotoo PAW GT2** for any of them. It syncs **music**
(MP3, AAC, FLAC and WAV) and **album covers** inside your songs to the
card. These players have no built-in memory. Playlists, audiobooks,
podcasts and photos aren't synced.

The PAW 6000 (microSD) and the PAW Pico have their own pages:
[Lotoo PAW 6000](lotoo-paw-6000.md) and [Lotoo PAW Pico](lotoo-paw-pico.md).

What QueueSync knows comes from Lotoo's manuals and reviews, not yet from a
real player. If something here is wrong on yours, please say so on the
player list's page on GitHub, with what you saw: a real player's report
counts for more than a manual.

---

## Before you start

QueueSync can't recognize these players when you connect them, so the
first time, choose **Lotoo PAW GT2** under **Player** in the setup window.

Lotoo's manuals list **MP3**, **AAC** (M4A), **FLAC** and **WAV** (and APE,
Ogg and DSD), not Apple Lossless or AIFF. Songs it can't play aren't
copied; the Music tab lists them under **can't be synced**. Turn on
**Convert songs the PAW GT2 can't play** (its **General** tab) to send
them as FLAC instead.

Lotoo's manuals describe only playlists you make on the player, so
QueueSync doesn't sync playlist files. They describe no audiobook or
podcast section and no picture viewer.

The card can be SD up to 2 TB (Lotoo).

---

## Album art

With **Add covers** on (the player's **General** tab), QueueSync puts the
album's cover from Apple Music, as a 500-pixel JPEG, inside the copy of
each song that has no art of its own. The player shows it on the playback
screen. Lotoo doesn't give a size limit. Songs with their own art are
copied as they are, and your Mac's files never change.

---

## Connect your player

1. Put the SD card in your player before you connect it: it has no
   built-in memory.
2. Connect the player to your Mac with a USB-C cable and choose
   **Storage** on its screen. On the Mjolnir, use the USB-C port for USB
   DAC and Storage, not the charging one. The player can't change mode
   until you unplug it.
3. Your Mac shows the card as a drive named after the card.
4. When you're done, eject the card before you unplug the player.

You can also put the card in a card reader. Turn the player off before you
take the card out.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music** and its own **.queuesync** folder;
leave that folder, it's how QueueSync knows what it put there. It never
touches **UPGRADE**, where Lotoo's firmware updates go.

---

## Update the library on your player

Eject the card and unplug the player when QueueSync is done. Lotoo says to
update the player's music database after changing music on the card, or
songs removed from the card break its playlists. Taking the card out and
putting it back in also updates it. **Folders** on the player shows the
card straight away, without waiting for the database.

---

## Card format

QueueSync never erases or formats your card. If QueueSync says it's in a
format the player can't read, this is how to fix it.

**Formatting erases everything on it.** Copy anything you want to keep off
it first.

**The maker's way.** Lotoo's manuals say to format a card in the player:
it offers to format a card it can't read, and the GT2 and Mjolnir have
**Format** in the SD card's information.
