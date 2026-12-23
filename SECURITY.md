# Security policy

QueueSync writes to your player's card or drive and reads your Music library,
so we take security and data-safety problems seriously.

## Supported versions

Only the **latest release** is supported. Please check that a problem still
happens in the newest version from
[Releases](https://github.com/PaleoLabs/QueueSync/releases) before reporting it.

## Reporting a vulnerability

Please **don't open a public issue** for a security problem. Report it
privately instead:

1. Go to the repository's **Security** tab.
2. Choose **Report a vulnerability** (GitHub's private reporting).

Include what you did, what you expected, what happened, your macOS and
QueueSync versions, your player and its firmware, and, if you can, the steps
to reproduce it. Please don't attach your music library, playlists or card
contents.

This is a small volunteer project, so replies are best effort. We'll
acknowledge a report as soon as we can, work on a fix for confirmed problems,
and credit you in the release notes unless you'd rather we didn't.

## What counts

Examples of problems we want to hear about privately:

- QueueSync writing, moving or deleting anything outside the confirmed card or
  drive (the path guard is meant to make this impossible).
- Any change to your Apple Music library or `~/Music`, Apple Books, the
  Podcasts app or your Photos library (QueueSync only reads them).
- A downloaded firmware file being accepted without passing its checks.
- A player list being used without a valid signature.
- Data about you or your library being sent anywhere. The only network
  access is for firmware (checking for new releases, and the downloads you
  start) and daily checks for the signed list of players and for new
  versions of QueueSync.
- A way to make QueueSync damage files on a card without you asking.

Ordinary bugs, such as a song not syncing, belong in
[Issues](https://github.com/PaleoLabs/QueueSync/issues).

## Using QueueSync safely

- Keep a backup of your Mac and of anything on the card that matters.
- Download QueueSync only from this repository's Releases, and check the
  SHA-256 checksum listed there.
