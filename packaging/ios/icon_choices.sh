#!/bin/sh
# The app's icon and the icons a player can pick in the game (the BUTTONS
# panel's ICON row; the owner's standard, shared by the iOS ports).
#
#   icon_choices.sh <choices dir> <app bundle> <work dir> <min iOS> [asset catalog]
#
# <choices dir> holds the icons as square PNGs, in the order the row shows
# them, by name: 1-red.png, 2-blue.png... The first is the app's icon
# (AppIcon); each other one becomes an alternate icon (AppIcon-<name>, e.g.
# AppIcon-blue). Any size: each is made 1024 x 1024. With no PNGs there, the
# asset catalog's own AppIcon is the icon and there are no choices.
# [asset catalog] is copied in first, so its other assets still go in (a port
# with one of its own: launch colour...); an AppIcon made from the choices
# replaces its AppIcon.
#
# Runs actool (macOS, Xcode) into the bundle, puts the icon keys it reports
# into the bundle's Info.plist (in place of any icon keys there), and, with
# two or more icons, writes the row's list SWIconChoices (the names, first
# the app's) and a small picture of each, IconChoice-<name>.png (180 px). The
# app shows ICON only when SWIconChoices has two or more. Run before signing.
set -eu
CHOICES=$1 APP=$2 WORK=$3 MINOS=$4 CATALOG=${5:-}
PLIST="$APP/Info.plist"
rm -rf "$WORK"
mkdir -p "$WORK/Icons.xcassets"
if [ -n "$CATALOG" ]; then cp -R "$CATALOG"/. "$WORK/Icons.xcassets/"; fi
printf '{"info":{"author":"xcode","version":1}}\n' > "$WORK/Icons.xcassets/Contents.json"

NAMES=
ALT_FLAGS=
n=0
if [ -d "$CHOICES" ]; then
    for f in $(ls "$CHOICES" | grep -i '\.png$' | sort); do
        stem=$(printf '%s' "${f%.*}" | sed -E 's/^[0-9]+-//; s/[^A-Za-z0-9]+/-/g')
        if [ $n -eq 0 ]; then name=AppIcon; else name=AppIcon-$stem; ALT_FLAGS="$ALT_FLAGS --alternate-app-icon $name"; fi
        set_dir="$WORK/Icons.xcassets/$name.appiconset"
        rm -rf "$set_dir"; mkdir -p "$set_dir"
        sips -s format png -z 1024 1024 "$CHOICES/$f" --out "$set_dir/icon.png" >/dev/null
        printf '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}\n' > "$set_dir/Contents.json"
        sips -z 180 180 "$set_dir/icon.png" --out "$WORK/IconChoice-$name.png" >/dev/null
        NAMES="$NAMES $name"
        n=$((n + 1))
    done
fi
[ -d "$WORK/Icons.xcassets/AppIcon.appiconset" ] || { echo "icon_choices.sh: no icon (no PNG in $CHOICES, no AppIcon in the catalog)" >&2; exit 1; }

# shellcheck disable=SC2086
xcrun actool "$WORK/Icons.xcassets" --compile "$APP" --platform iphoneos \
    --minimum-deployment-target "$MINOS" --target-device iphone --target-device ipad \
    --app-icon AppIcon $ALT_FLAGS \
    --output-partial-info-plist "$WORK/icons-Info.plist" \
    --output-format human-readable-text --notices --warnings

PB=/usr/libexec/PlistBuddy
for k in CFBundleIconFile CFBundleIconFiles CFBundleIcons CFBundleIcons~ipad SWIconChoices; do
    $PB -c "Delete :$k" "$PLIST" >/dev/null 2>&1 || true
done
rm -f "$APP"/IconChoice-*.png
$PB -c "Merge $WORK/icons-Info.plist" "$PLIST"
if [ $n -ge 2 ]; then
    $PB -c "Add :SWIconChoices array" "$PLIST"
    i=0
    for name in $NAMES; do
        $PB -c "Add :SWIconChoices:$i string $name" "$PLIST"
        cp "$WORK/IconChoice-$name.png" "$APP/"
        i=$((i + 1))
    done
fi
echo "icon_choices.sh: $n icon(s):$NAMES"
$PB -c "Print :CFBundleIcons" "$PLIST" | head -40
