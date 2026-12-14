# Lotoo PAW Pico

QueueSync knows Lotoo's **PAW Pico** on Lotoo's own firmware. It syncs
**music** (MP3, AAC, Apple Lossless, FLAC, WAV and AIFF) to the PAW Pico's
**built-in memory**, the drive named **PAWPICO**. The PAW Pico has no
screen and no card slot, so there are no covers, and playlists, audiobooks,
podcasts and photos aren't synced.

Lotoo's touch players have their own pages:
[Lotoo PAW 6000](lotoo-paw-6000.md) and [Lotoo PAW GT2](lotoo-paw-gt2.md).

What QueueSync knows comes from Lotoo's manual, not yet from a real PAW
Pico. If something here is wrong on yours, please say so on the player
list's page on GitHub, with what you saw: a real player's report counts for
more than a manual.

---

## Before you start

QueueSync can't recognize the PAW Pico when you connect it, so the first
time, choose **Lotoo PAW Pico** under **Player** in the setup window. Its
built-in memory, **PAWPICO**, is known by its name.

Lotoo's manual lists **MP3**, **AAC** (M4A), **Apple Lossless**, **FLAC**,
**WAV** and **AIFF**, among others, so every song from Apple Music can be
copied as it is.

Lotoo's manual says nothing about playlist files, so QueueSync doesn't sync
them. It describes no audiobook or podcast section.

---

## Connect your player

1. Connect the PAW Pico to your Mac with its USB cable.
2. Your Mac shows a drive named **PAWPICO**, the PAW Pico's built-in
   memory.
3. When you're done, eject **PAWPICO** before you unplug the PAW Pico.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music** and its own **.queuesync** folder;
leave that folder, it's how QueueSync knows what it put there. It never
touches **pawpico.coe**, Lotoo's firmware update file.

---

## Update the library on your player

Eject **PAWPICO** and unplug the PAW Pico when QueueSync is done. Lotoo's
manual doesn't say how the PAW Pico finds new music.

---

## Card format

QueueSync never erases or formats the PAW Pico's memory. If QueueSync says
it's in a format the PAW Pico can't read, this is how to fix it.

**Formatting erases everything on it.** Copy anything you want to keep off
it first.

**The maker's way.** Lotoo's manual says not to format the PAW Pico unless
you have to. If you do, on a Mac: in Disk Utility, erase **PAWPICO** as
**ExFAT** with the **Master Boot Record** scheme (Lotoo's manual), and
keep the name **PAWPICO** so QueueSync still knows it.
