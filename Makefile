# mac-to-tv: install, start and test it with the same commands on macOS and Linux. `make` lists them.
# Works with the GNU make 3.81 that macOS ships.

OS   := $(shell uname -s)
ARCH := $(shell uname -m)

TORRSERVER_VERSION := MatriX.147.2
TORRSERVER         := bin/TorrServer
PYTHON             ?= python3

ifeq ($(OS),Darwin)
  PLATFORM := macOS
  TS_OS    := darwin
  TOOLS    := ffmpeg ffprobe yt-dlp
else ifeq ($(OS),Linux)
  PLATFORM := Linux
  TS_OS    := linux
  # qrencode: the ffmpeg of Ubuntu cannot draw the QR code
  TOOLS    := ffmpeg ffprobe yt-dlp qrencode
else
  $(error mac-to-tv runs on macOS and Linux, not on "$(OS)")
endif

# The folder of videos; empty: the server's default (~/Movies, or the videos folder of the Linux desktop)
MOVIES ?=

ifneq ($(filter x86_64 amd64,$(ARCH)),)
  TS_ARCH := amd64
else ifneq ($(filter arm64 aarch64,$(ARCH)),)
  TS_ARCH := arm64
else ifneq ($(filter armv7%,$(ARCH)),)
  TS_ARCH := arm7
else ifneq ($(filter i386 i686,$(ARCH)),)
  TS_ARCH := 386
endif

.DEFAULT_GOAL := help
.PHONY: help setup tools check run lan test

help:
	@echo "mac-to-tv on $(PLATFORM) ($(ARCH))"
	@echo
	@echo "  make setup   install what it needs: ffmpeg, yt-dlp, TorrServer"
	@echo "  make check   show what is installed and what is missing"
	@echo "  make run     start it, for this computer only"
	@echo "  make lan     start it, for the phones and computers of the local network too"
	@echo "  make test    run the tests"
	@echo
	@echo "Options: MOVIES=folder, PORT=8765, TV_IP=address"
	@echo "Example: make lan MOVIES=/data/films PORT=9000"

setup: tools $(TORRSERVER)
	@$(MAKE) --no-print-directory check

ifeq ($(OS),Darwin)
tools:
	@command -v brew >/dev/null || { echo "Homebrew is needed first: https://brew.sh"; exit 1; }
	brew install yt-dlp ffmpeg ffmpeg-full
else
# yt-dlp does not come from the distribution: its version is too old for YouTube. The "deno" extra is the JavaScript
# engine YouTube requires.
tools:
	@if command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null && command -v qrencode >/dev/null; then \
	  echo "ffmpeg, qrencode: already installed"; \
	elif command -v apt-get >/dev/null; then sudo apt-get install -y ffmpeg qrencode; \
	else echo "Install ffmpeg (with libx264) and qrencode with your package manager, then run make setup again."; exit 1; fi
	@if command -v yt-dlp >/dev/null; then echo "yt-dlp: already installed"; \
	elif command -v uv >/dev/null; then uv tool install "yt-dlp[default,deno]"; \
	elif command -v pipx >/dev/null; then pipx install "yt-dlp[default,deno]"; \
	else echo "Install uv (https://docs.astral.sh/uv) or pipx, then run make setup again."; exit 1; fi
endif

# Downloaded beside, then renamed: an interrupted download never passes for the program
$(TORRSERVER):
	@test -n "$(TS_ARCH)" || { echo "No TorrServer known for $(ARCH)"; exit 1; }
	@mkdir -p bin
	curl -fL -o $@.part https://github.com/YouROK/TorrServer/releases/download/$(TORRSERVER_VERSION)/TorrServer-$(TS_OS)-$(TS_ARCH)
	@chmod +x $@.part && mv $@.part $@

# Only Python is indispensable: without the others, the page opens and part of it does not work
check:
	@echo "$(PLATFORM) ($(ARCH))"
	@$(PYTHON) -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null \
	  || { echo "  MISSING  $(PYTHON) 3.10 or later"; exit 1; }
	@echo "  ok       $(PYTHON)"
	@for tool in $(TOOLS); do \
	  if command -v $$tool >/dev/null; then echo "  ok       $$tool"; else echo "  MISSING  $$tool (make setup)"; fi; done
	@if test -x $(TORRSERVER); then echo "  ok       $(TORRSERVER)"; else echo "  MISSING  $(TORRSERVER), for torrents (make setup)"; fi

run: check
	$(PYTHON) server.py $(if $(MOVIES),"$(MOVIES)")

lan: check
	$(PYTHON) server.py $(if $(MOVIES),"$(MOVIES)") --lan

test:
	$(PYTHON) -m unittest
