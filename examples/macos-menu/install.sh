#!/bin/sh
# The frame on a Mac's desktop: Birds.app keeps the collage as every display's
# picture, in each display's shape, and switches the BirdWeather station from the
# menu bar. Links the `birds` command into ~/.local/bin, builds Birds.app into
# ~/Applications, and starts it now and at every login. The menu lists and
# switches through `birds`, so its station list is the one at the top of ./birds.
#
#   sh install.sh            build, install and start
#   sh install.sh --remove   stop it and remove the app, its login job and the link
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
APP="$HOME/Applications/Birds.app"
LINK="$HOME/.local/bin/birds"
LABEL=local.birds.menu
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true

if [ "${1:-}" = "--remove" ]; then
  rm -rf "$APP" "$PLIST" "$LINK"
  echo "Removed."
  exit 0
fi

# The app sets the desktop picture now; the older wallpaper job would fight it.
sh "$HERE/../wallpaper-macos.sh" --remove >/dev/null

mkdir -p "$(dirname "$LINK")" "$APP/Contents/MacOS" "$(dirname "$PLIST")"
ln -sf "$HERE/birds" "$LINK"
swiftc -swift-version 5 -O -o "$APP/Contents/MacOS/Birds" "$HERE/Birds.swift" "$HERE/Wallpaper.swift" "$HERE/main.swift"
cp -f "$HERE/Info.plist" "$APP/Contents/Info.plist"

cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/Birds</string></array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
PLIST

launchctl bootstrap "$DOMAIN" "$PLIST"
echo "Birds is in the menu bar. To remove it: sh $HERE/install.sh --remove"
