# Shokz OpenSwim Pro

QueueSync knows the **Shokz OpenSwim Pro** swimming headphones on Shokz's
own firmware. It syncs **music** (MP3, AAC, FLAC and WAV), **audiobooks**
and **podcasts** to the OpenSwim Pro's **built-in memory**, the drive named
**SWIM PRO**. The OpenSwim Pro has no screen, so there are no covers or
photos, and playlists aren't synced.

The older OpenSwim (formerly Xtrainerz) isn't on the list: Shokz no
longer sells it.

What QueueSync knows comes from Shokz's manual and guides, not yet from a
real OpenSwim Pro. If something here is wrong on yours, please say so on
the player list's page on GitHub, with what you saw: a real player's
report counts for more than a manual.

---

## Before you start

QueueSync can't recognize the OpenSwim Pro when you connect it, so the
first time, choose **Shokz OpenSwim Pro** under **Player** in the setup
window. Its built-in memory, **SWIM PRO**, is known by its name.

Shokz lists **MP3**, **AAC** (M4A), **FLAC** and **WAV**, among others,
but not Apple Lossless or AIFF. Its manual says FLAC and WAV play up to
24-bit and 96 kHz. Songs it can't play aren't copied; the Music tab lists
them under **can't be synced**. Turn on **Convert songs the OpenSwim Pro
can't play** (its **General** tab) to send them as FLAC instead, at most
24-bit and 96 kHz.

Shokz says nothing about playlist files, so QueueSync doesn't write them.
The "playlists" you switch between in the Shokz app or with the buttons
seem to be folders; Shokz doesn't say.

---

## Play order

Shokz says the OpenSwim Pro may not play songs in the order of their
file names, and that numbering them may not set the order either. No one
has yet shown what order it does use. Use the **Shokz app** (5.6.0 or
later) to choose the order (in order or shuffled) and to switch folders.
On the headphones, hold **Volume +** or **Volume −** about 2 seconds in MP3
mode to skip to the next or previous folder (after Shokz's firmware
update).

---

## Audiobooks and podcasts

QueueSync puts audiobooks in **Audiobooks** and podcasts in **Podcasts**,
the folders Shokz suggests. Shokz doesn't describe the OpenSwim Pro
keeping your place in a book or an episode, so it may start a file from
the beginning. Use the folder buttons to get to them.

---

## Connect your player

1. Connect the OpenSwim Pro to your Mac with its magnetic charging cable;
   Shokz says to use only that cable.
2. Your Mac shows a drive named **SWIM PRO**, the OpenSwim Pro's built-in
   memory. If it doesn't, reconnect the cable and check that Finder shows
   external disks.
3. When you're done, eject **SWIM PRO** before you unplug the OpenSwim Pro.
   Shokz warns that unplugging during a copy can damage files.

QueueSync puts music in **Music**, one folder per artist and album. It
never changes anything outside **Music**, **Audiobooks**, **Podcasts** and
its own **.queuesync** folder; leave that folder, it's how QueueSync knows
what it put there.

---

## Update the library on your player

Eject **SWIM PRO** and unplug the OpenSwim Pro when QueueSync is done, then
switch it to MP3 mode. Shokz doesn't describe a library to update.

---

## Card format

QueueSync never erases or formats the OpenSwim Pro's memory. If QueueSync
says it's in a format the OpenSwim Pro can't read, this is what to do.

**The maker's way.** Shokz says not to format the OpenSwim Pro with Disk
Utility or other disk tools: delete files on it instead. If its memory
still can't be read, contact
[Shokz support](https://shokz.com/pages/openswimpro-support).
