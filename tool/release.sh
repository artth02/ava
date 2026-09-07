#!/usr/bin/env bash
#
# Build A.V.A release bundles into release/<platform>/.
#
#   tool/release.sh [macos|windows|linux|all]     (default: all)
#
# Flutter cannot cross-compile desktop targets, so each platform only builds on
# its own host OS; `all` builds what this host can and skips the rest.
#
# Env toggles:
#   SKIP_TESTS=1   skip `flutter analyze` + `flutter test` gate
#   CODEGEN=1      run build_runner before building (generated files are
#                  committed, so normally unnecessary)
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET="${1:-all}"
ROOT="$(pwd)"
OUT="$ROOT/release"
VERSION="$(grep -m1 '^version:' pubspec.yaml | sed 's/version:[[:space:]]*//' | tr -d '[:space:]')"
NAME="${VERSION%%+*}"
HOST="$(uname -s)"

c_info='\033[36m'; c_warn='\033[33m'; c_err='\033[31m'; c_ok='\033[32m'; c_off='\033[0m'
log()  { printf "${c_info}▸ %s${c_off}\n" "$*"; }
warn() { printf "${c_warn}! %s${c_off}\n" "$*" >&2; }
ok()   { printf "${c_ok}✓ %s${c_off}\n" "$*"; }
die()  { printf "${c_err}✗ %s${c_off}\n" "$*" >&2; exit 1; }

sha() { # <file>  → append sha256 to the sibling checksums.txt
  local d b
  d="$(cd "$(dirname "$1")" && pwd)"; b="$(basename "$1")"
  if command -v shasum >/dev/null; then (cd "$d" && shasum -a 256 "$b" >> checksums.txt)
  elif command -v sha256sum >/dev/null; then (cd "$d" && sha256sum "$b" >> checksums.txt)
  fi
}

prep() {
  log "A.V.A release $VERSION   host=$HOST   target=$TARGET"
  flutter pub get >/dev/null
  flutter gen-l10n >/dev/null 2>&1 || true
  [[ "${CODEGEN:-0}" == 1 ]] && dart run build_runner build --delete-conflicting-outputs
  if [[ "${SKIP_TESTS:-0}" != 1 ]]; then
    log "analyze + test gate"
    flutter analyze
    flutter test
  fi
}

build_macos() {
  [[ "$HOST" == Darwin ]] || { warn "skip macOS — needs a macOS host"; return; }
  log "flutter build macos --release"
  flutter build macos --release
  local app zip dir="$OUT/macos"
  app="$(find build/macos/Build/Products/Release -maxdepth 1 -name '*.app' | head -1)"
  [[ -n "$app" ]] || die "no .app produced"
  mkdir -p "$dir"; : > "$dir/checksums.txt"
  zip="$dir/ava-$NAME-macos.zip"; rm -f "$zip"
  ditto -c -k --sequesterRsrc --keepParent "$app" "$zip"
  sha "$zip"
  ok "$zip"
}

build_windows() {
  case "$HOST" in MINGW*|MSYS*|CYGWIN*|Windows*) ;; *)
    warn "skip Windows — needs a Windows host (run from Git Bash / MSYS)"; return ;;
  esac
  log "flutter build windows --release"
  flutter build windows --release
  local src="build/windows/x64/runner/Release"
  [[ -d "$src" ]] || src="build/windows/runner/Release"
  [[ -d "$src" ]] || die "no Release folder produced"
  local dir="$OUT/windows" zip
  mkdir -p "$dir"; : > "$dir/checksums.txt"
  zip="$dir/ava-$NAME-windows-x64.zip"; rm -f "$zip"
  if command -v powershell >/dev/null; then
    powershell -NoProfile -Command \
      "Compress-Archive -Path '$(cygpath -w "$src")\\*' -DestinationPath '$(cygpath -w "$zip")' -Force"
  else
    (cd "$src" && zip -qr "$zip" .)
  fi
  sha "$zip"
  ok "$zip"
}

build_linux() {
  [[ "$HOST" == Linux ]] || { warn "skip Linux — needs a Linux host"; return; }
  [[ -d linux ]] || { log "scaffolding linux/"; flutter create --platforms=linux . >/dev/null; }
  log "flutter build linux --release"
  flutter build linux --release
  local src
  src="$(find build/linux -type d -name bundle -path '*release*' | head -1)"
  [[ -n "$src" ]] || die "no linux bundle produced"
  local dir="$OUT/linux" tgz
  mkdir -p "$dir"; : > "$dir/checksums.txt"
  tgz="$dir/ava-$NAME-linux-x64.tar.gz"; rm -f "$tgz"
  tar -C "$(dirname "$src")" -czf "$tgz" "$(basename "$src")"
  sha "$tgz"
  ok "$tgz"
}

case "$TARGET" in
  macos)   prep; build_macos ;;
  windows) prep; build_windows ;;
  linux)   prep; build_linux ;;
  all)     prep; build_macos; build_windows; build_linux ;;
  *) die "usage: tool/release.sh [macos|windows|linux|all]" ;;
esac

log "done — see $OUT/"
