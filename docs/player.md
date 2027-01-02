# Playing music in the terminal

The player needs mpv, and ffmpeg to read tags and album art. It can play any file, and does more with tracks from
an [indexed collection](collection.md). It also plays [carts](carts.md): jingles and stings, over the music.

## The player and its screen

Run `segue player` in a shell session.

The player is two parts: a daemon in the background that owns the two mpv instances and does the playing, and
a screen that shows what it's doing. `segue player` starts the daemon if it isn't already running, then
connects to it. Leaving the screen with 'q' leaves the music playing - run `segue player` again, in any
terminal, to pick it back up - and 'Q' (or `segue shutdown`) stops the daemon too. Several screens can be
connected at once, and closing the terminal or a crash in the screen doesn't stop the music.

Shutting down fades the music out and puts the track that was playing back at the front of the queue (along with
one already lined up to cut in after it), so it plays first, from the top, next time.

The daemon listens on a socket in `SEGUE_HOME` and writes anything it has to say to `player.log` beside it.
`segue daemon` runs it in the foreground instead, which is handy for watching what it does.

The screen takes over the display in that terminal, drawing with ANSI escapes rather than curses - which is
what lets it show the album art beside the track, in any terminal that speaks the kitty graphics protocol
(ghostty, kitty and wezterm all do). In a terminal that doesn't, or one too narrow to fit it, the art is simply
left out.

Pause with ' ', stop with 's', play (resume) with 'p' and skip with 'n'. '?' shows every key over the playlist,
a group to a line, and '?' or escape puts the playlist back - keys still work while it's up, so they can be
tried with it in view.

Below what's playing is the playlist: everything still queued, with each track's length and - while the player
is going to carry on by itself - the time it's due to start, with crossfades taken off. The header sums it up
with the total length and when the playlist runs out.

Pick a track with 'j' and 'k' (or the arrow keys), move it up or down the running order with 'K' and 'J', and
take it out with 'x'. The positions shown are the same ones `segue remove` and `segue swap` take, and changes
made from another shell show up in the player straight away.

## Adding tracks to the queue

`segue queue folder_containing_audio_files audio_file.mp3` will place any number of audio files in the queue
and the player should immediately start playing the first track.

## Queueing from the index

`segue add 4f0 4f2` queues tracks by their library id, in the order the ids are given.

Ids are written in base 36 to keep them short, and a run of them can be given as a range - `4f0-4f9`, or just
`4f0-9`, since the end of a range only has to carry the digits that differ from its start. Queueing an album is
usually `segue search` followed by one range.

Tags come from the index rather than from the file, so this doesn't touch the drive the music is on.

## Viewing queue contents

`segue list` will list currently queued tracks with an estimated start time if the player is currently running
and playing a track.

## Managing queue

`segue clear` will clear all queued tracks.

`segue remove 2` will remove the queued track at index position 2.

`segue swap 2 4` will swap the tracks at index positions 2 and 4.

## Media controls

`segue pause` will pause, `segue stop` will stop and `segue play` will resume.

`segue skip` will fade out the current track and start the next one (unless the queue is empty).

## Talking over the music

`d` in the player (or `segue duck` from another shell) dips the music so you can talk over it, and the same key
brings it back up. While it's down the player shows `▼ ducked` beside the status. It stays down through a
crossfade or a new track until you bring it back, so a transition mid-link doesn't blast the next song in at
full volume.

The dip is 12dB over half a second by default. `duck_db` and `duck_seconds` in `~/.segue/preferences.yml`
change it. It's set in decibels because mpv's volume is cubic: half volume on mpv is 18dB down, not 6.

## Optional features

A number of features can be turned on/off while the player is running that will determine certain behaviour:

`segue autoplay off` will cause the player to stop and politely wait after the current track has finished.
`segue autoplay on` and tracks will start playing again.
`a` in the player flips it either way.

`segue crossfade off` will turn off crossfading so new tracks will start once the previous one is completely
finished.

`segue loudness off` will play every track at the level it was mastered at. Otherwise each track that
`segue analyse` has measured is turned up or down to sound as loud as the rest: to -16 LUFS by default, or
`segue loudness -14` for another target, and `segue loudness on` to go back to -16. A quiet track is only turned up
as far as its peak allows, so it never clips, and a track not measured yet plays as it is. From another shell the
change takes effect from the next track; `l` in the player flips it for the playing track at once, which is the way
to hear what it's doing, and keeps whatever target was set. The header shows `+loudness` with the playing track's
gain beside it, `-6.5dB` say.

`segue scrobble on` will turn on last.fm scrobbling - you will require your own application api key and secret
to enable this.

## Playing a collection that isn't on this machine

The index keys every track by its path relative to the directory that was scanned, which is also how object
stores hold them. Anything serving that same tree over http can be played from directly - mpv loads a url
exactly as it loads a file, so the crossfade doesn't know the difference.

[rclone](https://rclone.org) is the easiest way to put one in front of a collection. It speaks to most places
music might be kept - Backblaze B2, Amazon S3 and the other S3 compatible stores, Google Drive, Dropbox, an
sftp host, or a directory on another machine:

    rclone serve http remote:collection --addr localhost:8080 --vfs-cache-mode full --vfs-cache-max-size 20G

    segue remote http://localhost:8080

`segue remote off` goes back to playing from local files, and `segue remote` on its own says which it is doing.

Whatever serves the collection has to expose it under the same relative paths the index was built from:
scanning a directory and serving that same directory is what makes a key like `Artist/Album/01 Track.flac`
resolve at both ends. Scan while the collection is attached, play from the url once it isn't.

Configuring a cache on that server is worth it. Crossfading opens the next track five seconds before the
current one ends, which is not long to open a connection and buffer over it - so segue reads the start of the
next track, and warms its album art, while the current one is still playing. A cache is what turns that into a
track already sitting on local disk by the time the fade starts.

If the server can't be reached, or the drive is unplugged, the player says so and keeps the queue, looking again every ten
seconds until it's back. Library tracks play from the collection instead if it's attached. A single track that isn't there
is skipped, which `~/.segue/player.log` has a note of.

Nothing in segue authenticates. `rclone serve` is expected to be listening on localhost, holding the
credentials itself, which keeps them out of segue and out of the urls handed to mpv.

Tracks queued from a path rather than from the index are always played from where they sit, so a remote
collection and a one-off local file can share a queue.
