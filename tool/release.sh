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
#   AVA_INSTALLER_DATADIR=<folder>   test installers only (see build_windows_installer)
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

  # The C++ runtime DLLs go in the folder first: both the zip and the installer need them, and a
  # machine without the Visual C++ Redistributable cannot start the app otherwise.
  log "bundling the Visual C++ runtime"
  powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$ROOT/tool/bundle_vc_runtime.ps1")" \
    -Target "$(cygpath -w "$src")"

  # CIG's SDK terms: their licence and notices travel with every copy. The app also holds them
  # as assets (Live data settings); these are the copies a person can read in the folder.
  mkdir -p "$src/licenses/star-citizen-sdk"
  cp lib/game/data/telemetry/proto/{LICENSE,NOTICE} "$src/licenses/star-citizen-sdk/"

  # The game data: the two halves as loose files next to ava.exe, which the app reads where they
  # are (universe_db_locator.dart) until it has fetched newer ones. Missing is a warning, not a
  # failure: the app then gets its data on the first start. Nothing from this machine's own app
  # data is ever bundled.
  local corpus="$ROOT/build/corpus"
  rm -f "$src"/{universe,game-live,online}.sqlite
  if [[ -f "$corpus/game-live.sqlite" && -f "$corpus/online.sqlite" ]]; then
    log "bundling the game data ($(du -ch "$corpus/game-live.sqlite" "$corpus/online.sqlite" | tail -1 | cut -f1), $(grep -o '"gameVersion": *"[^"]*"' "$corpus/game-live.json"))"
    cp "$corpus/game-live.sqlite" "$corpus/online.sqlite" "$src/"
  else
    warn "no game data in build/corpus: the app will download it. Run tool/lore/refresh_corpus.ps1 first to bundle it"
  fi

  zip="$dir/ava-$NAME-windows-x64.zip"; rm -f "$zip"
  if command -v powershell >/dev/null; then
    powershell -NoProfile -Command \
      "Compress-Archive -Path '$(cygpath -w "$src")\\*' -DestinationPath '$(cygpath -w "$zip")' -Force"
  else
    (cd "$src" && zip -qr "$zip" .)
  fi
  sha "$zip"
  ok "$zip"

  build_windows_installer "$src" "$dir"
}

# Inno Setup's compiler: on PATH, or where its installer puts it (per machine or per user).
find_iscc() {
  local c
  if command -v iscc >/dev/null; then command -v iscc; return; fi
  for c in "/c/Program Files (x86)/Inno Setup 6/ISCC.exe" \
           "/c/Program Files/Inno Setup 6/ISCC.exe" \
           "${LOCALAPPDATA:-}/Programs/Inno Setup 6/ISCC.exe"; do
    [[ -f "$c" ]] && { printf '%s' "$c"; return; }
  done
  return 1
}

# Setup.exe next to the zip. Without Inno Setup this is a warning locally (the zip still
# works), an error on CI, where a release without its installer would go out unnoticed.
#   AVA_INSTALLER_DATADIR=<folder>   test builds only: where the uninstaller looks for the user
#                                    data (see installer/ava.iss and tool/smoke_installer.ps1)
build_windows_installer() { # <Release dir> <output dir>
  local iscc
  if ! iscc="$(find_iscc)"; then
    [[ "${CI:-}" == true ]] && die "Inno Setup (iscc) not found"
    warn "skip the installer — Inno Setup 6 not found (winget install JRSoftware.InnoSetup)"
    return
  fi
  log "building the installer ($NAME)"
  # Absolute Windows paths: iscc resolves relative ones against installer/, not the repo root.
  local args=("/DAppVersion=$NAME" "/DSourceDir=$(cygpath -w "$(cd "$1" && pwd)")" "/O$(cygpath -w "$(cd "$2" && pwd)")")
  [[ -n "${AVA_INSTALLER_DATADIR:-}" ]] && args+=("/DDataDir=$AVA_INSTALLER_DATADIR")
  # Git Bash would rewrite "/DName=value" and "/Odir" into Windows paths; the values are
  # already Windows paths (cygpath above), so switch that conversion off for this call.
  MSYS2_ARG_CONV_EXCL='*' "$iscc" "${args[@]}" "$(cygpath -w "$ROOT/installer/ava.iss")"
  local setup="$2/ava-$NAME-windows-x64-setup.exe"
  [[ -f "$setup" ]] || die "Inno Setup did not produce $setup"
  sha "$setup"
  ok "$setup"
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
