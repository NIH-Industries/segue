# Looking after a collection

The index of your music, and what segue learns by listening to it. Both the [Segue app](app.md) and the
[terminal player](player.md) use it. If you only want the app, `segue setup` does the scanning and listening for you.

## Indexing a collection

`segue scan /Volumes/music` walks a directory, reads the tags out of every audio file below it and records them
in an index at `~/.segue/library.db`.

The first run is slow, because reading tags means running ffmpeg over every file. Later runs only read the
files whose size or modification time has changed, so a rescan of an unchanged collection takes seconds.

Tracks are keyed by their path relative to the directory that was scanned, rather than by their absolute path
- which is also how an object store holds them, so the index stays meaningful when the files themselves are
somewhere other than the drive they were scanned from. The directory is remembered, so `segue scan` on its own does
the same one again.

An interrupted scan costs nothing: the index is updated in place as the walk proceeds, and tracks whose files
have gone away are only dropped once a scan has finished walking.

## Searching the index

`segue search aphex sel` lists indexed tracks matching every word given, against artist, album, title and album
artist. Words match on their start, so part of a name is enough.

Each line begins with the track's library id, which is what `segue add` takes.

## Cue points

A track from the library can carry marks that say how it's played on air:

| Mark | Command name | What it does |
| --- | --- | --- |
| cue in | `in` | where playback starts, skipping silence or a count-in |
| intro | `intro` | where the vocal comes in - the player counts down to it so you can talk over the intro |
| gap | `gap` | where a long silence in the middle of the track is left |
| resume | `resume` | where it's picked up again, past the silence |
| start next | `next` | where the next track starts, in place of five seconds before the end |
| outro | `outro` | where the ending starts, counted down the same way |
| cue out | `out` | where playback stops, trimming trailing silence |

`segue cue 4f0` shows a track's marks, `segue cue 4f0 intro 0:14.5` sets one and `segue cue 4f0 intro off`
clears it. Times are seconds or minutes and seconds, with fractions if you want them.

Marks can be set as the track plays, which is the easiest way to get them right by ear. In the player, `m` then
a key marks the playing track where it has got to - `i` in, `t` intro, `n` next, `o` outro, `u` out - and `M`
then the same key clears a mark set by hand. `segue mark intro` and `segue unmark intro` do the same from another
shell. The mark takes effect at once, so marking the cue out stops the track there, and the player shows the
playing track's marks beneath it.

A start-next mark at the very end - within a second of cue out - means the next track starts as this one stops,
and that handover is a cut rather than a crossfade: the next track comes in at full volume with no gap, which is
what a song that stops dead wants. With crossfading turned off every track is followed that way, so an album
plays back to back without gaps.

A start-next mark short of the end means the track fades out by itself from there, so the next track comes in at
full volume straight away rather than being faded up from nothing, which would swallow its opening. What's left of
the old track's fade is taken down to its cue out underneath it. A track with no start-next mark gets an even
five second crossfade, and so does a skip, whatever the ending. Every fade moves in small steps, so it's a slope
rather than a staircase.

`segue analyse` listens to every track in the index that it hasn't listened to yet, and works out the marks from
how loud the track is along the way: cue in past any leading silence, cue out before any trailing silence, and
start next where a fading ending drops well below the body of the track (never more than ten seconds before the
end) - or right at the end for a track that stops dead, so it cuts. Twenty seconds or more of silence part way
through is there to hide another track, as CDs in the 90s liked to, so it's skipped after a couple of seconds and the
hidden track plays. `segue analyse 4f0-4f9` listens to just those
tracks again. A mark set by hand always wins over one it found, and clearing the hand-set one brings the found one
back.

It has to decode every track from end to end, so a whole collection takes hours. It runs one ffmpeg per core,
writes each track as it finishes, and picks up where it left off when run again, so it's fine to stop it with
ctrl-c. A track whose file has changed since is listened to again.

It only ever reads the collection from where it was scanned - never from a remote one, since listening means
reading every byte - and does nothing when that isn't there, so run it with the drive attached. A track that
can't be found is left for the next run rather than marked as done.

Tracks queued from files with `segue queue` rather than from the library are listened to by the player itself,
in the background, one at a time: the playing track first, then the queue in order. A listen takes about a second,
so everything queued has its marks and loudness long before its turn - even the first track picks up its loudness
and its ending a moment after it starts, and only its cue in comes too late to use. What it hears is kept in
`~/.segue/files.db` by path, and heard again if the file changes. Files that aren't on this machine are never read.

It also keeps the shape of the track, which the player draws across the screen above the carts: what's played in
green, what's to come in white, and anything the marks leave out, like the silence before a hidden track, in grey.
The shapes are kept apart from the library in `~/.segue/waveforms.db`, at 400 bytes or so a track.

The same listen measures how loud each track is (its EBU R128 integrated loudness, and its peak), so tracks from
different eras and masters can be played at about the same level - see [`segue loudness`](player.md#optional-features).

Marks are kept in the index against the track rather than in the queue, so a rescan leaves them alone, and one
set while a track is waiting in the queue still counts when it plays. The playlist's start times and lengths
come from them too. Tracks queued from a path rather than from the index have no marks.

## Audio quality

`segue quality` measures how good each track in the index really sounds, and `segue search` then shows it at the end
of each line: `lossless`, or the bitrate it sounds like, in red below 160k and yellow below 192k.

That isn't always the bitrate a file claims. An mp3 encoder cuts off the highest frequencies, lower for a lower
bitrate, and encoding the result again at 320k can't bring them back - so a sharp edge in the spectrum gives away
what a file used to be. It can miss one in music with little treble to cut, and old recordings that fade out gently
up there are taken at their word.

It listens to half a minute from the middle of each track, so it needs the drive attached. It can be stopped and run
again to carry on.
