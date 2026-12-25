# Using mac-to-tv

Installing, running, leaving it on, reaching it from a phone, and what is kept where. For what happens behind each
button, see [how-it-works.md](how-it-works.md).

## Installing

The computer must be on the same local network as the TV. What to have before `make setup`:

- **macOS**: [Homebrew](https://brew.sh).
- **Linux**: Python 3.10 or later, `git`, `make`, `curl`, and [uv](https://docs.astral.sh/uv) or `pipx` (to install a
  recent `yt-dlp`). Without `apt`, also install `ffmpeg` and `qrencode` with your package manager.

```sh
git clone https://github.com/Edracoon/mac-to-tv.git && cd mac-to-tv
make setup     # installs what is missing
make check     # shows what is installed and what is not
make test      # runs the tests
```

The [Makefile](../Makefile) detects the system (macOS or Linux) and the processor. `make setup` does the following,
which you can also do by hand:

```sh
# macOS (Python 3 comes with yt-dlp; so does deno, which yt-dlp needs for YouTube)
brew install yt-dlp ffmpeg ffmpeg-full

# Linux (the yt-dlp of the distributions is often too old for YouTube; the "deno" extra is what it needs for YouTube)
sudo apt-get install ffmpeg qrencode
uv tool install "yt-dlp[default,deno]"     # or: pipx install "yt-dlp[default,deno]"

# Both: the torrent engine, TorrServer, version MatriX.147.2. Replace <system> with:
#   darwin-arm64 (Apple Silicon Mac), darwin-amd64 (Intel Mac),
#   linux-amd64 (PC), linux-arm64 (64-bit ARM), linux-arm7 (32-bit ARM), linux-386 (32-bit PC)
mkdir -p bin
curl -fL -o bin/TorrServer \
  https://github.com/YouROK/TorrServer/releases/download/MatriX.147.2/TorrServer-<system>
chmod +x bin/TorrServer
```

| Tool | Role | Required? |
|---|---|---|
| `python3` (≥ 3.10) | runs `server.py` | yes |
| `yt-dlp` | finds the video streams of a link (YouTube…) | for links |
| `ffmpeg` | muxes picture + sound on the fly, thumbnails | for links |
| `ffmpeg-full` (macOS only) | burns the subtitles into the picture (Homebrew's standard `ffmpeg` lacks the `subtitles` filter) | for subtitles |
| `qrencode` (Linux only) | draws the QR code when `ffmpeg` cannot | for the QR code |
| `bin/TorrServer` | progressive playback of torrents | for torrents |

Versions used during development (November 2026): Python 3.15.2, yt-dlp 2026.10.26, ffmpeg 9.0.2, TorrServer MatriX.147.2.
YouTube changes often: if a link fails, start by updating `yt-dlp`: `brew upgrade yt-dlp` on macOS,
`uv tool upgrade yt-dlp` (or `pipx upgrade yt-dlp`) on Linux.

### Video conversion on Linux

Burning subtitles into the picture and converting a format the TV or the browser does not read are done by `libx264`, on
the processor (a Mac has a hardware encoder for it). Measured on a 12-thread laptop: 1.7 times the playback speed for a
4K clip with subtitles, 2.3 times when converting it to 1080p. A machine that falls below 1 stutters: expect it on a
Raspberry Pi in 4K. Movies played without conversion are not concerned.

Your `ffmpeg` must include `libx264` and the `subtitles` filter, as Ubuntu's does. Fedora's own `ffmpeg-free` has no
`libx264`: take the `ffmpeg` of RPM Fusion.

## Running

```sh
make run       # for this computer only → open http://127.0.0.1:8765
make lan       # for the phones and computers of the local network too
make run MOVIES=/path/to/folder PORT=9000 TV_IP=192.168.1.20     # every option can be left out
```

- `MOVIES` is the folder of your own files. Default: `~/Movies` on macOS, the videos folder of your desktop on Linux.
- Without make: `python3 server.py [movies_folder] [--lan]` (same default folder).

- On first launch, the page opens the TV search; the choice is saved in `config.json`.
- Environment variables: `PORT` (default `8765`), `TV_IP` (forces a TV without going through the page).
- The first time a video is sent, macOS asks to allow Python to accept incoming connections: accept, otherwise the TV cannot read the stream.
  On Linux, if a firewall is on, allow TCP port 8765 from the local network. It can also block the TV search: if no TV
  shows up, try with the firewall off.
- `server.py` starts and stops TorrServer by itself (port 8090, local only).
- Stopping: Ctrl-C, or `kill $(lsof -ti tcp:8765 -sTCP:LISTEN)`. Log: `server.log` if started with `> server.log 2>&1`.
- The computer must stay on and awake during playback.

## Running it all the time (service)

To leave it running on a computer that stays at home:

```sh
./service.sh install [movies_folder]   # start now, at every login, and restart if it crashes
./service.sh status                    # is it running?
./service.sh logs                      # follow server.log
./service.sh uninstall                 # stop and remove the service
```

- It installs a service of your account that runs `server.py --lan`: a launchd agent on macOS
  (`~/Library/LaunchAgents/com.mac-to-tv.plist`), a systemd user service on Linux
  (`~/.config/systemd/user/mac-to-tv.service`).
  Nothing system-wide is changed, and `uninstall` removes everything.
- **Sleep**: while the server runs, the computer stays awake when it is plugged in (the server starts `caffeinate -s` on macOS,
  `systemd-inhibit` on Linux). On battery, or with a laptop lid closed, it sleeps as usual: playback stops, and the server resumes on wake.
  For a laptop used as a server, leave it plugged in with the lid open.
- **After a reboot** the server starts once you log in. On Linux, `loginctl enable-linger` makes it start without a login.
- At each start the server tidies up: cache files older than a week are deleted, `server.log` is emptied above 5 MB,
  and a TorrServer left behind by a killed server is stopped.
- The QR button next to the remote button shows the local network link, key included, as a QR code: scan it
  from a phone instead of typing the address. The code is drawn by `ffmpeg-full`, or `qrencode` on Linux (`GET /api/qr.png`).
- From a phone, use the name printed at startup (`http://<computer-name>.local:8765/?key=…`; on Linux, `.local` needs Avahi) rather than the IP address,
  which can change on a laptop.
- If YouTube links stop working, update the extractor: `brew upgrade yt-dlp`, or `uv tool upgrade yt-dlp` on Linux.

## Network and security

- By default, the UI and the API only answer on `127.0.0.1`.
- **Access from a phone or another PC**: start with `make lan` (or `python3 server.py --lan`). The server then prints an address
  like `http://192.168.1.18:8765/?key=…`. Open it once on the device: the key is remembered for one year (cookie).
  The key is in `lan-key.txt`; delete this file and restart to change it (the devices will have to open the new link).
  Without the key, a device on the network gets a refusal (403). Access stays limited to the local network: do not forward this port on the router.
- **What a device holding the key can and cannot do.** It can use the whole interface: remote, catalog, launching
  videos. It cannot read the Mac's files: the server only opens files inside the movies folder (and its own cache),
  after resolving `..` and symbolic links, and only media files. Torrents are accepted as magnet links, hashes or web
  addresses, never as a local path. A TV can only be selected at a private network address.
- **The video being played** is served at `/media/<token>/…` (random token, renewed on every send). That address is
  never given to the page, and the server only answers it for the selected TV: the TV itself tells anyone on the
  network what it is playing, so the token alone is not treated as a secret.
- `lan-key.txt` is readable by its owner only.
- Not covered: the link is plain HTTP, so the key can be captured by someone listening on the Wi-Fi; and the TV's own
  network remote has no protection, with or without this project. Use `--lan` on networks you trust.
- Reserve the TV's IP in the router (static DHCP lease); if it changes, just choose the TV again in the page.

## Folders

| Folder | Contents | Copy to another Mac? |
|---|---|---|
| `server.py`, `sources.py`, `subs.py`, `tv.py`, `index.html`, `tests/`, `Makefile`, `service.sh`, `README.md`, `CONTRIBUTING.md` | the application | yes |
| `config.json` | chosen TV and add-on list | yes, if you want to keep them |
| `lan-key.txt` | local network access key (created by `--lan`) | no, it is recreated |
| `progress.json` | movies started or finished and their position | yes, if you want to keep the history |
| `bin/` | TorrServer | no, download it again (architecture-specific binary) |
| `cache/` | "Download first" videos, thumbnails, subtitles; files older than a week are deleted at startup | no |
| `torrserver-data/` | TorrServer settings and log | no |
