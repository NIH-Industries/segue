# frozen_string_literal: true

module Segue
  # What segue can do, grouped by who would want it: someone getting their music
  # to the Segue app needs none of the player, and the other way around.
  module Help
    TEXT = <<~HELP
      Usage: segue <command>

      FOR THE SEGUE APP - get your music to your phone, tablet or Mac

        setup: get a collection to the app, asking for what it needs - start here, as it does all the rest
        setup key: show a code for the app to scan, making another key for it in Backblaze
        setup undo: empty the bucket that setup made, and forget it

        The steps that setup takes, along with scan, analyse and quality below:
        sync [remote]: make a bucket match the collection with rclone, asking before deleting anything
        publish [remote/off]: put the library beside the music for the app, and upload it with rclone
        covers: collect a small cover for every album in the library

      FOR BOTH - look after your collection

        scan [path]: index the tags of every track under a directory
        search words: find indexed tracks by artist, album or title
        analyse [ids]: listen to library tracks and find their cue points (all not yet done, or the ids given)
        quality [ids]: measure how good library tracks really sound (all not yet done, or the ids given)
        cue id [in|intro|gap|resume|next|outro|out] [time|off]: show or set a library track's cue points

      FOR THE PLAYER - play music in this terminal, with mpv

        Playing:
        player: show the player, starting it in the background if it isn't running
        play: resume after pause/stop
        pause: pause current track (resume with play)
        stop: stop the player (resume with play)
        skip: skip the current track
        duck: dip the music to talk over it, or bring it back up
        mark in|intro|gap|resume|next|outro|out: mark the playing track where it has got to
        unmark in|intro|gap|resume|next|outro|out: clear a mark set by hand on the playing track
        history: display play history
        shutdown: stop the player running in the background
        daemon: run the player with no screen, in the foreground (player starts one by itself)

        The queue:
        queue paths: queue folders or files containing music tracks
        add ids: queue tracks by their library id, as shown by search
        list: list current queue
        remove a: remove track from queue at index position a
        swap a b: swap tracks in queue at index positions a and b
        clear: clear queue

        Carts:
        cart [1-0|next|prev]: fire a cart in the current set, move between sets, or list the set
        carts: show the whole cart wall on a screen of its own

        Settings:
        autoplay on/off: continue playing tracks or stop at the end of current track
        crossfade on/off: 5 second crossfade when changing tracks
        loudness on/off/-16: even out how loud tracks sound, to a target in LUFS (default -16)
        remote bucket/url/off: play library tracks from a bucket that rclone knows, or a url, instead of local files
        scrobble on/off: send track information to last.fm (requires an api key)

      help: show this
      version: print the segue version

      Guides: https://github.com/NIH-Industries/segue#guides
    HELP
  end
end
