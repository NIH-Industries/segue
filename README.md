# Segue

Segue looks after a music collection, and plays it with each track fading into the next. A *segue* is the radio and DJ
term for that transition.

There are two ways to use it, and neither needs the other:

- **Get your music to the [Segue app](https://github.com/NIH-Industries/segue-apple)** on a phone, tablet or Mac. segue uploads
  your collection somewhere private, and the app plays it from there.
- **Play music in the terminal**, with a crossfading queue daemon for [mpv](https://mpv.io) - kind of like `mpd` but
  nowhere near as flexible or useful.

Both can use what it learns by listening to your tracks: where the music really starts and ends, and how loud it is.

## Installation

To get a collection ready for the [Segue app](https://github.com/NIH-Industries/segue-apple), follow
[Play your own music](https://nih-industries.github.io/segue/). On a Mac, this installs segue with the ruby, ffmpeg and
rclone it needs, leaving only mpv for playing music in the terminal:

    brew trust nih-industries/tap
    brew install nih-industries/tap/segue

Or put it together yourself:

`brew install mpv` (or your platform's equivalent) is only required by the player - segue looks for `mpv` on your
`PATH`, and needs 0.38 or later.

`brew install ffmpeg` is required for reading tags and album art, and for listening to tracks.

`brew install rclone` is required for uploading a collection.

`brew install terminal-notifier` is optional depending on whether you want notifications when new tracks
start. Notifications carry the album art where the track has any.

This gem can be installed with `gem install segue`.

## Getting your music to the app

    segue setup

It asks where your music is, uploads it, and shows a code for the app to scan. Run it again when you have more music.
[Play your own music](https://nih-industries.github.io/segue/) goes through it step by step.

## Playing music in the terminal

    segue queue ~/Music/some_album
    segue player

'?' shows the keys, and 'q' leaves the screen with the music still playing. To find tracks by name rather than by path,
index your collection first:

    segue scan ~/Music
    segue analyse
    segue search aphex sel
    segue add 4f0-4f9

## Guides

Running `segue` by itself lists every command, grouped the same way.

| Guide | For | Commands |
| --- | --- | --- |
| [Getting your music to the app](docs/app.md) | the app | `setup` `sync` `publish` `covers` |
| [Looking after a collection](docs/collection.md) | both | `scan` `search` `analyse` `quality` `cue` |
| [Playing music in the terminal](docs/player.md) | the player | `player`, the queue, media controls and settings |
| [Carts](docs/carts.md) | the player | `cart` `carts` |

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `SEGUE_HOME` | `~/.segue` | Where preferences, history and the queue are kept |
| `SEGUE_MPV` | `mpv` | The mpv executable to launch |

Keeping all state under one directory means segue can be run alongside vlcraptor (or a second copy of itself,
with a different `SEGUE_HOME`) without the two fighting over the same queue.

## How the player works

The player daemon starts two instances of mpv and uses those to play any tracks placed in the queue.

Why two instances? mpv doesn't support crossfading between tracks, so this crossfades by starting the other
mpv instance playing the next track and adjusting the volume of both.

This is a rewrite of [vlcraptor](https://github.com/markryall/vlcraptor), which did the same thing with two
copies of the VLC desktop app. mpv is a better fit: it's a headless binary rather than a `.app` bundle, it
speaks JSON over a unix socket instead of a line oriented telnet interface, and it runs anywhere rather than
only where VLC happens to be installed in `/Applications`.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests.
You can also run `bin/console` for an interactive prompt that will allow you to experiment.

The mpv IPC client is covered by specs that talk to a fake mpv over a unix socket, so the test suite does not
require mpv to be installed.

The apps have the rules for cues, fades and loudness in their own languages, and test them against segue's answers in
`spec/fixtures/playing-rules.json`. When a rule changes, run `rake rules` and copy that file to the apps.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update
the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for
the version, push git commits and the created tag, and push the `.gem` file to
[rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/NIH-Industries/segue.
