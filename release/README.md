# A.V.A release bundles

Built by `tool/release.sh` — **not committed** (see `.gitignore`).

```bash
tool/release.sh            # every target this host can build
tool/release.sh macos      # just one
tool/release.sh windows
tool/release.sh linux
```

**From a Mac you cannot build the Windows/Linux bundles** — Flutter has no
desktop cross-compilation. Use CI: push a `vX.Y.Z` tag and
`.github/workflows/release.yml` builds all three on native runners and attaches
them to a GitHub Release (run it via *Actions ▸ release ▸ Run workflow* to just
get artifacts without a tag).

Locally, each platform builds only on its own OS:

| Target  | Host needed | Output |
|---------|-------------|--------|
| macOS   | macOS       | `release/macos/ava-<version>-macos.zip` |
| Windows | Windows (run the script from Git Bash / MSYS) | `release/windows/ava-<version>-windows-x64.zip` |
| Linux   | Linux (with the desktop toolchain) | `release/linux/ava-<version>-linux-x64.tar.gz` |

Each folder also gets a `checksums.txt` (SHA-256). The script runs
`flutter analyze` + `flutter test` first — set `SKIP_TESTS=1` to bypass.

## What's in a bundle / what isn't

The local engines are **not** packaged (they're large and licensed separately):

- **whisper.cpp** — put `whisper-server` + `whisper-cli` next to the executable
  or on `PATH`, and a ggml model in
  `<app-support>/com.ava.ava/models/` (`ggml-tiny.bin` / `ggml-base.bin`).
- **Embedding classifier** (intent parsing) — drop `model_quantized.onnx` +
  `vocab.txt` (`Xenova/all-MiniLM-L6-v2`) into `<app-support>/embedding/`.

Voice trigger stays off until whisper.cpp is found; intent parsing degrades to
keyword-only until the embedding model is found; the dev command field works
regardless.

## macOS Gatekeeper

The `.app` is unsigned. On first launch:

```bash
xattr -dr com.apple.quarantine /Applications/ava.app
```
