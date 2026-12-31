#!/bin/zsh
# Construit mMOUSE.app : signée par le certificat local stable puis installée dans ~/Applications/Applications Personnelles.
#   DEV=1        : édition de développement « mMOUSE DEV.app » (bundle id …dev, données à part), dans le dossier du projet, non installée.
#   NO_INSTALL=1 : ne pas installer.   UNIVERSAL=1 : arm64 + x86_64 (publication).   VERSION=x.y.z : version.
set -euo pipefail
cd "$(dirname "$0")"
TOOLS=/Volumes/SKYRIM/TOOLS
VERSION="${VERSION:-$( (git tag --list 'v[0-9]*' --sort=-v:refname 2>/dev/null || true) | head -1 | sed 's/^v//')}"
VERSION="${VERSION:-0.1.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
if [ -n "${DEV:-}" ]; then APP="mMOUSE DEV.app"; ID="fr.stephan.mmouse.dev"; NAME="mMOUSE DEV"; OPT=(-Onone -g); else APP="mMOUSE.app"; ID="fr.stephan.mmouse"; NAME="mMOUSE"; OPT=(-O); fi
DEST="${MMOUSE_INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"

# fichiers communs : Socle et mise à jour automatique, recopiés à chaque build
# TitleBand.swift reste propre à mMOUSE (bandeau avec les actions, maquette validée) : le modèle Socle du 08/12 les a déplacées dans PageHeader.
for f in Socle.swift InterfaceZoom.swift; do [ -f "$TOOLS/DESIGN/Socle/swift/$f" ] && cp "$TOOLS/DESIGN/Socle/swift/$f" Sources/$f; done
for f in Updater.swift UpdaterView.swift; do [ -f "/Volumes/OWC 6To/TAF/DEV/_TOOLS/shared/$f" ] && cp "/Volumes/OWC 6To/TAF/DEV/_TOOLS/shared/$f" Sources/$f; done
# dépôt public : aucune mention personnelle dans les fichiers communs recopiés
sed -i '' -e "s/St.phan/l'auteur/g" Sources/Socle.swift Sources/TitleBand.swift Sources/InterfaceZoom.swift Sources/Updater.swift Sources/UpdaterView.swift
[ -f assets/mMOUSE.icns ] || ./assets/make_icon.sh

rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build
ARCHS=(arm64); [ -n "${UNIVERSAL:-}" ] && ARCHS=(arm64 x86_64)
for arch in $ARCHS; do
  swiftc $OPT -swift-version 5 -target $arch-apple-macos14.0 -o build/mMOUSE-$arch Sources/*.swift
done
if [ ${#ARCHS[@]} -gt 1 ]; then lipo -create build/mMOUSE-arm64 build/mMOUSE-x86_64 -output "$APP/Contents/MacOS/mMOUSE"; else cp build/mMOUSE-arm64 "$APP/Contents/MacOS/mMOUSE"; fi

sed -e "s/__ID__/$ID/g" -e "s/__NAME__/$NAME/g" -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp assets/mMOUSE.icns "$APP/Contents/Resources/AppIcon.icns"
# Le catalogue garde le fond coloré quand macOS affiche les icônes en sombre (l'icns seul passe au noir).
[ -f assets/compile/Assets.car ] || ./assets/make_car.sh
cp assets/compile/Assets.car "$APP/Contents/Resources/"
cp Resources/drawings.json Resources/mice.txt "$APP/Contents/Resources/"
cp -R Resources/fonts "$APP/Contents/Resources/"
for l in Resources/*.lproj; do cp -R "$l" "$APP/Contents/Resources/"; done
rm -rf build

SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -x "$SIGN" ]; then "$SIGN" "$APP"; else codesign --force --deep -s - "$APP"; fi
echo "OK : $APP"

if [ -z "${DEV:-}" ] && [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  osascript -e "tell application id \"$ID\" to quit" 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/"
  echo "Installée : $DEST/$APP"
fi
