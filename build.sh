#!/bin/zsh
# Compile, signe et installe ScreenMyMac dans ~/Applications.
set -e
cd "${0:A:h}"
APP=build/ScreenMyMac.app
rm -rf build/ScreenMyMac.app build/AppIcon.iconset
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources build/AppIcon.iconset
swiftc -O -swift-version 5 -target arm64-apple-macosx15.0 Sources/*.swift -o $APP/Contents/MacOS/ScreenMyMac
swiftc icon.swift -o build/icon && build/icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o $APP/Contents/Resources/AppIcon.icns
cp Info.plist $APP/Contents/
# Une identité stable conserve l'autorisation d'enregistrement d'écran d'une version à l'autre.
ID=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --sign "${ID:--}" $APP
codesign --verify --strict $APP
pkill -x ScreenMyMac && sleep 1 || true
mkdir -p ~/Applications
rm -rf ~/Applications/ScreenMyMac.app
ditto $APP ~/Applications/ScreenMyMac.app
echo "Installé : ~/Applications/ScreenMyMac.app"
