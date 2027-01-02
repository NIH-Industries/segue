# Getting your music to the Segue app

How `segue setup` and the commands behind it work. To just get it done, follow
[Play your own music](https://nih-industries.github.io/segue/) instead. None of this needs mpv or the
[terminal player](player.md).

Setup runs these for you, and each can be run by itself: `segue scan`, `segue analyse` and `segue quality`, which are
in [Looking after a collection](collection.md), and `segue sync`, `segue publish` and `segue covers`, which are below.

## Setup

`segue setup` does everything that the [Segue app](https://github.com/NIH-Industries/segue-apple) needs, asking for
what it doesn't know. It scans, uploads and publishes first, so there's something to play, and then offers to find covers and
listen to every track. Run it again after being stopped, or with more music.

It says what it will do in Backblaze first. Given a master key, it makes a private bucket and two keys that reach only that:
one to upload with, and a read-only one for the app, which it shows as a code to scan. Those are kept in
`~/.segue/bucket.yml`, which only you can read, and the master key isn't kept. Files deleted from that bucket can be got back
for 30 days. Say no, and it tells you how to make the bucket and keys yourself, then checks that they do no more than they
should. If `segue sync` or `segue publish` has already been told where to send things, it uses that instead.

If the music goes anywhere but Backblaze, setup asks how the app will get at it: a web address, or S3 and anything like it.
It checks that the app could play from there before it shows a code. An S3 key that can change the music is refused, which
it finds out by trying to write a small file. The answer is kept in `~/.segue/app.yml`, which only you can read. Say not
yet if there's nothing to give it so far, and run `segue setup key` when there is, or to change what you said.

The code is a link, with every value percent encoded. An app that opens one should ask before using it, since any web page
can have a link in it:

    segue://source?kind=backblaze&id=<key ID>&key=<application key>
    segue://source?kind=s3&server=<address>&region=<region>&bucket=<name>&id=<key ID>&key=<secret>
    segue://source?kind=web&address=<address>&user=<name>&password=<password>

For Backblaze, `segue setup key` makes another read-only key, named after the device it's for, and shows its code. It works for any
private bucket in the account, whether or not setup made it. That's for a new device, or to replace a key that was deleted
because a device was lost.

To keep the collection on a computer at home instead, and reach it through Tailscale, follow
[Keep your music on a computer at home](https://nih-industries.github.io/segue/home.html).

`segue setup undo` empties the bucket that setup made, old versions and all, so that Backblaze will let it be deleted, and
forgets the keys. It won't empty a bucket that was there before setup was.

## Mirroring the collection

`segue sync b2:my-music` makes a bucket match the collection with rclone, and remembers where for next time. That
includes deleting what is no longer on the drive, so it lists what would go and asks first.

A track that has changed since it was uploaded is decoded from end to end before it replaces the bucket's copy. If it's cut
short or has parts that can't be read, that may be the only good copy left, so it's kept unless you say otherwise. New
tracks aren't held up by this: `segue analyse` says which may be damaged when it gets to them.

It won't run at all when the drive isn't connected: the directory has to be there, and so do most of the tracks in the
index. After clearing out a lot at once, run `segue scan` first so the index knows.

## Publishing the library

`segue publish` puts a copy of the index, the covers and the waveforms in a hidden `.segue` directory in the collection, where
[segue on a phone](https://github.com/NIH-Industries/segue-apple) looks for them. Mirroring the drive to a bucket with
`segue sync` takes them along with the music.

`segue publish b2:my-music` uploads them straight away as well, and remembers where for next time (`segue publish off`
forgets). It only ever changes `.segue` in the bucket. Sync the music first, so the phone isn't told about tracks that
haven't arrived.

`manifest.json` there names the files, each with a digest of what's in it before it was compressed. Waveforms are a sqlite
database like the one in `~/.segue/waveforms.db`, leaving out any file that isn't in the library. An app should ignore
files that it doesn't know about, and do without any that aren't there.

## Covers

`segue covers` collects a small cover for every album in the index into `~/.segue/covers.db`, from the art embedded in
its tracks or a cover kept beside them. An album is the tracks in a folder that share an album tag. The player finds
its own art as it plays, so this is only for other things that want to show the collection, such as
[segue on a phone](https://github.com/NIH-Industries/segue-apple).

It needs the drive attached. Run again, it only looks at albums that have changed or have no cover yet.
