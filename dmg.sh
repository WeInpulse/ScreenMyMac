#!/bin/zsh
# Crée build/ScreenMyMac-<version>.dmg à partir de l'app compilée par build.sh.
set -e
cd "${0:A:h}"
APP=build/ScreenMyMac.app
codesign --verify --strict $APP
V=$(plutil -extract CFBundleShortVersionString raw $APP/Contents/Info.plist)
STAGE=$(mktemp -d); chmod 755 "$STAGE"
trap 'rm -rf "$STAGE"' EXIT
ditto $APP "$STAGE/ScreenMyMac.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname ScreenMyMac -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov build/ScreenMyMac-$V.dmg
echo "Créé : build/ScreenMyMac-$V.dmg"
