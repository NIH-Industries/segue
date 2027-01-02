# Changelog

## Unreleased

## 0.8.0 - 2027-01-03

- Keep the queue when the drive is unplugged or the server isn't running, rather than throwing it all away. The player says
  what it can't reach, and carries on once it can. It plays from the drive meanwhile if that's attached
- `segue publish` leaves out where the collection is on your computer
- `segue publish` sends the waveforms too, for the Segue app to draw
- `segue remote b2:my-music` plays straight from a bucket, or anywhere else rclone reaches, with no `rclone serve` to run.
  Tracks are fetched ahead of time and kept, up to 20GB
- `segue` lists its commands by what they're for: the Segue app, the player in the terminal, or both. The readme is split
  into guides the same way

## 0.7.0 - 2027-01-02

- `segue setup` and `segue setup key` show a code for a web address or S3 too, after checking that the app could play from
  it. For S3, they won't take a key that can change your music
- Skip the minutes of silence before a hidden track. `segue analyse` finds them, and listens to every track again to
  do it
- The player shows the shape of the whole playing track, and where it's got to

## 0.6.1 - 2027-01-02

- A guide to keeping a collection on a computer at home, and playing it from anywhere with Tailscale
- Forget an album's cover when it's been taken out of its tracks, rather than keeping the old one

## 0.6.0 - 2026-12-31

- `segue setup key` makes another key for the app and shows its code, for another device or after losing one
- `segue setup undo` works with the real Backblaze, which refused how it asked what was in the bucket

## 0.5.0 - 2026-12-31

- `segue setup` shows a code for a phone to scan, and can open the app on this Mac, so there's no key to type
- `segue setup undo` empties the bucket that setup made, so it can be deleted, and forgets it
- `segue setup` says what it will do in Backblaze first, and can be given a bucket and keys made by hand instead of a
  master key
- `segue setup` says how long listening should take, and gets on with it when there are only a few tracks

## 0.4.0 - 2026-12-31

- `segue setup` gets a collection to the Segue app, making a private Backblaze bucket and the keys to it
- `segue sync` listens to tracks that have changed before it replaces the bucket's copies, and asks about any that seem
  damaged
- `segue analyse` says which tracks may be damaged
- Finds a cover beside a track whatever the case of its name, on Linux too

## 0.3.0 - 2026-12-30

- `segue covers` collects a small cover for every album in the library
- `segue quality` measures how good each track really sounds, seeing through low bitrate files that were encoded again
  at a higher one, and `segue search` shows it
- `segue publish` puts the library and covers beside the music, and in a bucket, for the phone to fetch
- `segue scan` on its own scans the same directory as last time
- `segue sync` mirrors the collection to a bucket, but not when the drive is missing, and asks before deleting
- Commands using the library at the same time wait for each other rather than failing

## 0.2.0 - 2026-12-22

- `segue scan` indexes a collection, and `segue search` and `segue add` find and queue tracks from it
- `segue remote` plays the library from a url
- The player runs as a daemon that screens connect to and leave
- The player shows the playlist, with start times and keys to reorder it, and album art
- Cue points, found by `segue analyse` or set by hand, say where tracks start, stop and hand over
- Hard endings cut straight to the next track, and fading ones bring it in at full level
- Loudness is evened out between tracks
- A cart wall fires short sounds over the music
- `d` or `segue duck` dips the music to talk over it
- Tracks queued from files get cues and loudness too
- Shutting down puts the playing track back at the front of the queue

## 0.1.0 - 2026-07-31

- First version: a crossfading queue on two instances of mpv, replacing vlcraptor
