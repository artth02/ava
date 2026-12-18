# Learnings — principal-engineer

Persistent rules learned from working on this project. Read at the start of
every task; maintained per the skill's "Self-Learning" section. One rule per
entry: `- YYYY-MM-DD — <rule>. Why: <trigger>.`

## User preferences

## Corrections (misses not to repeat)

## Project & toolchain facts
- 2026-12-17 — Use Flutter 3.47.4 (the `FLUTTER_VERSION` pinned in `.github/workflows/*.yml`), installed at `C:\src\flutter`. Why: matching CI avoids version drift; a fresh machine had no Flutter.
- 2026-12-17 — Windows builds need Developer Mode on (plugin symlinks), VS 2022 Build Tools with the C++ workload, and `nuget.exe` on PATH (`flutter_tts`'s CMake fails without it). Why: each one blocked the first build on a fresh machine.
- 2026-12-17 — After installing a tool, refresh PATH in the shell (`$env:Path = Machine + User`) and delete `build\windows` if CMake already failed once. Why: stale PATH and a cached CMake configure kept the old failure.
- 2026-12-17 — `flutter run -d windows` builds and starts `ava.exe`, then can fail with "Error waiting for a debug connection"; the app itself runs. Start `build\windows\x64\runner\Debug\ava.exe` directly to check it's up. Why: seen on first run, root cause not investigated.
