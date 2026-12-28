#!/bin/bash
# SIDPLAY für macOS – lokal vorbereiten, ohne GitHub oder den aktiven Feed zu ändern.
set -euo pipefail

SPARKLE_VERSION="2.11.1"  # Bei einem Sparkle-Update nur diese Zeile anpassen.
SPARKLE_BIN="$HOME/Library/Frameworks/Sparkle-$SPARKLE_VERSION/bin"
REPO="https://github.com/Alexco500/sidplay5"
FEED="sparkle/sidplay_appcast.xml"

usage() {
    cat <<EOF
Aufruf im Sidplay5-Projekt
  ./release.sh --check             Lokaler Release-Test mit Xcode-Projektsignatur
  ./release.sh                     Developer-ID-Build und signiertes ZIP, ohne Notarisierung
  ./release.sh --notarize PROFIL   Zusätzlich zur Notarisierung an Apple senden und Ticket anheften
  ./release.sh --app PFAD          Bereits notarisierte SIDPLAY.app aus Xcode verpacken

PROFIL ist ein gespeichertes Schlüsselbundprofil von xcrun notarytool.
Sparkle verwendet den vorhandenen EdDSA-Schlüssel im Schlüsselbund.
Der Appcast enthält nur den aktuellen Build mit seinem GitHub-Release-Link.
Werkzeuge: $SPARKLE_BIN
Ausgabe: build/releases/ (ohne Notarisierung unter build/previews/)
Kein Upload zu GitHub, kein Commit und keine Änderung an $FEED.
EOF
}

die() { printf 'Fehler: %s\n' "$*" >&2; exit 1; }
plist() { /usr/bin/plutil -extract "$2" raw -o - "$1"; }
zip_app() { /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$1"; }

mode=${1:-local}
case "$mode" in
    -h|--help) usage; exit 0 ;;
    --check) [[ $# == 1 ]] || die "Nur --check angeben." ;;
    --notarize|--app) [[ $# == 2 && -n ${2:-} ]] || die "Argument für $mode fehlt." ;;
    local) [[ $# == 0 ]] || die "Siehe --help." ;;
    *) usage >&2; exit 2 ;;
esac

if [[ $mode == --app ]]; then
    [[ -d "$2" ]] || die "App nicht gefunden: $2"
    app=$(cd "$2" && pwd -P)
    [[ ${app##*/} == SIDPLAY.app ]] || die "Erwartet wird SIDPLAY.app."
fi
cd "$(dirname "$0")"
root=$PWD
derived="$root/build/ReleaseDerivedData"
generator="$SPARKLE_BIN/generate_appcast"
[[ -x "$generator" ]] || die "Sparkle-Werkzeug fehlt: $generator"
[[ -f "$FEED" ]] || die "Appcast fehlt: $FEED"

check_sparkle() {
    local installed
    installed=$(plist "$1/Sparkle.framework/Resources/Info.plist" CFBundleShortVersionString)
    [[ $installed == "$SPARKLE_VERSION" ]] ||
        die "Sparkle im Framework ($installed) und in SPARKLE_VERSION ($SPARKLE_VERSION) stimmen nicht überein."
}
check_generator() {
    "$generator" --help >/dev/null ||
        die "generate_appcast lässt sich nicht starten. Bitte macOS-Freigabe und Pfad prüfen: $generator"
}
check_sparkle Frameworks
if [[ $mode != --check ]]; then check_generator; fi

if [[ $mode != --app ]]; then
    [[ $(git rev-parse --is-shallow-repository) == false ]] ||
        die "Die Release-Buildnummer benötigt die vollständige Git-Historie."
    revision=$(git rev-list --count HEAD)
    mkdir -p build
    log="$root/build/release-xcodebuild.log"
    # Das Projekt verwendet im Release-Build die Anzahl der Git-Commits.
    # Auch Quick Look erhält dieselbe Buildnummer.
    settings=("ARCHS=arm64 x86_64" ONLY_ACTIVE_ARCH=NO "CURRENT_PROJECT_VERSION=$revision")
    if [[ $mode != --check ]]; then
        settings+=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=Developer ID Application" OTHER_CODE_SIGN_FLAGS=--timestamp)
    fi
    echo "Baue SIDPLAY mit Sparkle $SPARKLE_VERSION (Build $revision) …"
    if ! xcodebuild -project SIDPLAY.xcodeproj -scheme SIDPLAY -configuration Release \
            -destination 'generic/platform=macOS' -derivedDataPath "$derived" \
            "${settings[@]}" build >"$log" 2>&1; then
        grep -E ': error:|^error:' "$log" | tail -10 >&2 || true
        die "Xcode-Build fehlgeschlagen. Protokoll: $log"
    fi
    app="$derived/Build/Products/Release/SIDPLAY.app"
fi

info="$app/Contents/Info.plist"
version=$(plist "$info" CFBundleShortVersionString)
build=$(plist "$info" CFBundleVersion)
key=$(plist "$info" SUPublicEDKey)
[[ $(plist "$info" CFBundleIdentifier) == org.sidmusic.sidplay ]] || die "Falsche Bundle-ID."
[[ $(plist "$info" SUFeedURL) == "$REPO/raw/main/$FEED" ]] || die "SUFeedURL passt nicht zu $FEED."
[[ -n "$key" && $key == "$(plist App/Configuration/Info.plist SUPublicEDKey)" ]] ||
    die "Der öffentliche Sparkle-Schlüssel passt nicht zum Projekt."
[[ $version =~ ^[0-9]+([.][0-9]+)*$ && $build =~ ^[1-9][0-9]*$ ]] ||
    die "Unerwartete Version oder Buildnummer: $version ($build)"
[[ $mode == --app || $build == "${revision:-}" ]] || die "Buildnummer weicht von Git ab."
check_sparkle "$app/Contents/Frameworks"
arches=" $(/usr/bin/lipo -archs "$app/Contents/MacOS/SIDPLAY") "
[[ $arches == *" arm64 "* && $arches == *" x86_64 "* ]] || die "Kein Universal-Build: $arches"
codesign --verify --deep --strict --verbose=1 "$app"

tag="v${version}_${build}"
prefix="$REPO/releases/download/$tag/"
release_url="$REPO/releases/tag/$tag"
echo "SIDPLAY $version ($build), SIDPlayer.framework $(plist "$app/Contents/Frameworks/SIDPlayer.framework/Resources/Info.plist" CFBundleShortVersionString)"
# Nicht versehentlich einen schon veröffentlichten Build erneut anbieten.
newer=$(/usr/bin/xmllint --nonet --xpath \
    "count(/rss/channel/item/*[local-name()='version' and number(.) >= $build])" "$FEED")
[[ $newer == 0 ]] || die "Der Appcast enthält bereits Build $build oder neuer."

if [[ $mode == --check ]]; then
    check_generator
    echo "Build und Werkzeugstart geprüft. Keine Sparkle-Signierung oder Notarisierung."
    exit 0
fi
codesign --verify --strict -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app" ||
    die "Die App benötigt eine Developer-ID-Application-Signatur."

base="$root/build/releases"
if [[ $mode == local ]]; then
    base="$root/build/previews"
    echo "Lokale Vorschau ohne Notarisierung. Für die Veröffentlichung --notarize oder --app verwenden."
fi
mkdir -p "$base"
work=$(mktemp -d "$base/$tag.XXXXXXXX")
trap 'printf "Arbeitsordner bei Abbruch: %s\n" "$work" >&2' EXIT
if [[ $mode == --notarize ]]; then
    # Nur die Kopie ändern, damit der Xcode-Build reproduzierbar bleibt.
    ditto "$app" "$work/SIDPLAY.app"
    app="$work/SIDPLAY.app"
    zip_app "$work/notary.zip"
    xcrun notarytool submit "$work/notary.zip" --keychain-profile "$2" --wait
    xcrun stapler staple "$app"
fi
if [[ $mode != local ]]; then
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose=2 "$app"
fi

# Der bisherige Feed dient nur zur Versionsprüfung. Im leeren Ausgabeordner
# erzeugt Sparkle einen neuen Feed für genau das fertig verpackte Release.
out="$work/files"
mkdir "$out"
zip="$out/SIDPLAY.zip"
xml="$out/${FEED##*/}"
zip_app "$zip"
"$generator" --download-url-prefix "$prefix" --link "$release_url" \
    --maximum-deltas 0 --maximum-versions 1 -o "$xml" "$out"

item="/rss/channel/item[*[local-name()='version' and text()='$build']]"
xpath() { /usr/bin/xmllint --nonet --xpath "$1" "$xml"; }
[[ $(xpath "count(/rss/channel/item)") == 1 &&
   $(xpath "count($item/enclosure)") == 1 &&
   $(xpath "string($item/*[local-name()='shortVersionString'])") == "$version" &&
   $(xpath "string($item/enclosure/@url)") == "${prefix}SIDPLAY.zip" &&
   $(xpath "string($item/enclosure/@length)") == "$(stat -f %z "$zip")" ]] ||
    die "Appcast und ZIP stimmen nicht überein."
signature=$(xpath "string($item/enclosure/@*[local-name()='edSignature'])")
[[ -n "$signature" ]] || die "EdDSA-Signatur fehlt. Sparkle-Schlüssel im Schlüsselbund prüfen."
# Mit dem öffentlichen Schlüssel aus der App prüfen, ohne den privaten Schlüssel auszulesen.
xcrun swift - "$zip" "$key" "$signature" "$xml" "SIDPLAY $version ($build)" "$release_url" <<'SWIFT'
import Foundation
import CryptoKit
let args = CommandLine.arguments
let data = try Data(contentsOf: URL(fileURLWithPath: args[1]), options: .mappedIfSafe)
guard let raw = Data(base64Encoded: args[2]), let signature = Data(base64Encoded: args[3]),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
      key.isValidSignature(signature, for: data) else {
    print("Fehler: Die ZIP-Signatur passt nicht zum SUPublicEDKey der App.")
    exit(1)
}
// Die EdDSA-Signatur des ZIPs bleibt beim Ergänzen der Release-Metadaten unverändert.
let url = URL(fileURLWithPath: args[4])
let feed = try XMLDocument(contentsOf: url, options: .nodeLoadExternalEntitiesNever)
guard let item = try feed.nodes(forXPath: "/rss/channel/item").first as? XMLElement,
      let title = item.elements(forName: "title").first else {
    print("Fehler: Im Appcast fehlt der Release-Titel.")
    exit(1)
}
title.stringValue = args[5]
item.addChild(XMLElement(name: "sparkle:releaseNotesLink", stringValue: args[6]))
try feed.xmlData(options: [.nodePrettyPrint, .nodeCompactEmptyElement]).write(to: url, options: .atomic)
SWIFT

[[ $(xpath "string($item/title)") == "SIDPLAY $version ($build)" &&
   $(xpath "count($item/*[local-name()='releaseNotesLink'])") == 1 &&
   $(xpath "string($item/*[local-name()='releaseNotesLink'])") == "$release_url" ]] ||
    die "Titel oder Release-Notes-Link im Appcast stimmt nicht."

# Erst nach erfolgreicher Prüfung als fertiges Ergebnis kennzeichnen.
dest="$work/geprueft"
mv "$out" "$dest"
trap - EXIT
printf '\nGeprüfte Dateien in %s\n' "$dest"
if [[ $mode != local ]]; then
    printf '1. SIDPLAY.zip im GitHub-Release %s bereitstellen.\n' "$tag"
    printf '2. Download prüfen: %sSIDPLAY.zip\n' "$prefix"
    printf '3. Danach %s durch %s ersetzen und veröffentlichen.\n' "$FEED" "$dest/${FEED##*/}"
fi
