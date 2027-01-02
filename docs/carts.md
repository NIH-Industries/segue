# Carts

A cart is a short sound fired with a single key over whatever is playing - a station id, a sting, a jingle, a
bed to talk over. Carts play on mpv instances of their own, so they never touch the queue or the crossfades, and
several can play at once.

Carts come in sets, one yaml file each in `~/.segue/carts`, in the order of their file names:

```yaml
name: Friday night
carts:
  "1": { file: ids/station-id.mp3, label: Station ID }
  "2": { file: stings/whoosh.mp3, label: Sting }
  "0": { file: beds/talk.mp3, label: Talk bed, loop: true }
```

Keys are the digits 1 to 0, a file is found relative to the set unless it's absolute, and a cart can be just a
file name, labelled after it. Edits are picked up within a couple of seconds, with nothing to restart.

In [the player](player.md), a digit fires that cart in the current set and the same digit again stops it - which is how a
looping bed ends. `[` and `]` move between sets. The line above the playlist names the current set and shows
each cart playing with the time it has left.

`segue carts` puts the whole wall on a screen of its own - two rows of five boxes laid out like the number row,
each with its key, label and length, lit up with a countdown while it plays and flagged if its file is missing.
Run it in a pane beside the player, or on another screen: only the cart keys and `q` work there, so nothing
pressed at the wall can touch what's on air, and leaving it leaves the music and the carts playing.

`segue cart` lists the current set, `segue cart 3` fires cart 3, and `segue cart next` or `segue cart prev`
moves between sets - so a macro pad or a stream deck can fire carts too.
