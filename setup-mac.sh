#!/bin/sh
# Sets up Fugleramme on a Mac: the frame in Docker, and a bird in the menu bar
# that keeps its collage as every display's desktop picture and switches the
# BirdWeather station. Run it again to update: it rebuilds the frame and keeps
# the saved settings.
#
#   curl -fsSL https://raw.githubusercontent.com/patrickcanny/fugleramme/main/setup-mac.sh | sh
#   sh setup-mac.sh            from a checkout: set up from that checkout
#   sh setup-mac.sh --remove   take it off this Mac; the settings stay in the
#                              Docker volume "fugleramme" until it is deleted
#
# STATION=<BirdWeather ID> picks a new frame's first station (default 15036,
# Evergreen, Colorado). FUGLERAMME_DIR is where a curl'd run clones to.
set -eu

REPO=https://github.com/patrickcanny/fugleramme.git
CONTAINER=fugleramme
IMAGE=fugleramme-local
PORT=8765  # examples/macos-menu expects the frame here
FRAME="http://localhost:$PORT"

say() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nSetup stopped: %s\n' "$*" >&2; exit 1; }

# Up to `seconds` for the command after them to succeed.
wait_for() {
  seconds=$1
  shift
  deadline=$(($(date +%s) + seconds))
  until "$@" >/dev/null 2>&1; do
    [ "$(date +%s)" -lt "$deadline" ] || return 1
    sleep 2
  done
}

# Run from a checkout, it is the code; piped from curl, $0 is the shell.
if [ -f "$0" ] && [ -d "$(dirname "$0")/src/fugleramme" ]; then
  DIR=$(cd "$(dirname "$0")" && pwd)
  CHECKOUT=1
else
  DIR=${FUGLERAMME_DIR:-$HOME/fugleramme}
  CHECKOUT=
fi

if [ "${1:-}" = "--remove" ]; then
  [ ! -d "$DIR/examples" ] || sh "$DIR/examples/macos-menu/install.sh" --remove
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
  echo "Removed. The settings are in the Docker volume 'fugleramme'; 'docker volume rm fugleramme' deletes them."
  exit 0
fi

say "Checking what this Mac needs"
if ! xcode-select -p >/dev/null 2>&1 || ! command -v swiftc >/dev/null 2>&1; then
  fail "Apple's command line tools are missing (git and the bird menu need them). Run 'xcode-select --install', then run this again."
fi
command -v docker >/dev/null 2>&1 \
  || fail "Docker Desktop is missing. Install it from https://www.docker.com/products/docker-desktop/, open it once, then run this again."
if ! docker info >/dev/null 2>&1; then
  echo "Starting Docker Desktop..."
  open -a Docker
  wait_for 180 docker info || fail "Docker Desktop did not start. Open it, wait for it to say it is running, then run this again."
fi

if [ -z "$CHECKOUT" ]; then
  if [ -d "$DIR/.git" ]; then
    say "Updating $DIR"
    git -C "$DIR" pull -q --ff-only
  else
    say "Downloading to $DIR"
    git clone -q "$REPO" "$DIR"
  fi
fi

say "Building the frame (the first build takes a few minutes)"
docker build -q -t "$IMAGE" "$DIR" >/dev/null
docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
docker run -d --name "$CONTAINER" --restart unless-stopped -p "$PORT:8080" -v fugleramme:/data \
  -e TZ="$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')" \
  -e FUGLERAMME_DETECTOR_KIND=birdweather \
  -e FUGLERAMME_DETECTOR_STATION="${STATION:-15036}" \
  "$IMAGE" >/dev/null
wait_for 120 curl -fs -o /dev/null "$FRAME/collage.png" \
  || fail "the frame did not draw a page. 'docker logs $CONTAINER' says why."

say "Adding the bird menu and the desktop picture"
sh "$DIR/examples/macos-menu/install.sh"

say "Done"
echo "Pick a station from the bird in the menu bar. The frame's settings are at $FRAME/admin."
case ":$PATH:" in
  *":$HOME/.local/bin:"*) echo "In a terminal, 'birds' lists and switches stations too." ;;
  *) echo "To use 'birds' in a terminal, add ~/.local/bin to your PATH." ;;
esac
echo "Update: run this again. Remove: sh $DIR/setup-mac.sh --remove"
