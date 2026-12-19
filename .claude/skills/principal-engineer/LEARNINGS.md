# Learnings — principal-engineer

Persistent rules learned from working on this project. Read at the start of
every task; maintained per the skill's "Self-Learning" section. One rule per
entry: `- YYYY-MM-DD — <rule>. Why: <trigger>.`

## User preferences
- 2026-12-18 — For a visual change, show each revision as a mockup and wait for a clear "build it"; a tweak to a mockup ("add a light tint") asks for the next mockup, not the build. Why: the user said "show me first" when a tweak was taken as a go.
- 2026-12-17 — Keep Kokoro's pauses between sentences at 480 ms after a statement and 650 ms after a question (`kSentencePause`/`kQuestionPause`); don't retune them without asking. Why: the user set these by ear with the Emma (British) voice; 380 was too short and 650 too long.
- 2026-12-19 — For small controls in the UI (play, stop), draw the icon alone, with no word beside it; let motion show a state rather than a label. Why: the user dropped "Speaking", then "Stop" and "Play", from the reply controls, one mockup at a time.

## Corrections (misses not to repeat)
- 2026-12-19 — Put hand-written facts about the game in the downloaded game data, not in an app asset (the asset stays only as a fallback). Why: the place lines were bundled in the app and the user asked "shouldn't everything be in the db?".
- 2026-12-18 — Stage files by name, never `git add -A`, and read `git status` before committing, not in the same command: other sessions edit this folder too. Why: a fetcher commit (`8c5d89f`) pushed another session's unreviewed settings-dialog work to master.
- 2026-12-18 — Never set up A.V.A (downloads, settings) through a copy launched from Claude's own shell, and never trust `%APPDATA%` as Claude's shell shows it: the desktop app virtualizes AppData for programs it starts, so those writes land in a private copy the user's own `flutter run` never sees. Check what the user's app sees from inside it (its VM service: `vm_service` `getInstances` + `evaluate`, e.g. on `ConsoleLog.history` or `SettingsStore`). Why: the Zipformer download and `stt.model` lived only in Claude's copy, so the user's A.V.A fell back to an uninstalled whisper and showed "not ready".
- 2026-12-17 — Edit project files with the Edit tool, never PowerShell `Set-Content`: on Windows PowerShell 5.1 `-Encoding utf8` writes a BOM. Why: a version bump that way put a BOM in `pubspec.yaml`.
- 2026-12-17 — Before recommending a change to a pipeline, confirm from the code which path actually runs; don't infer behaviour from CLAUDE.md prose. Why: a TTS plan assumed lore answers were spoken; they aren't.
- 2026-12-18 — Read a build's own log before saying it passed; a wrapper script or a background task's "exit code 0" only says the wrapper ended. Why: a crashed quality gate was reported as passed.
- 2026-12-19 — Before calling a CI failure a glitch, check every value in its error line against what it should be, and say what is unproven. Why: "channel: live" named the cause of the failed `corpus-game` run and was read past; the re-run failed the same way.

## Project & toolchain facts
- 2026-12-17 — Use Flutter 3.47.4 (the `FLUTTER_VERSION` pinned in `.github/workflows/*.yml`), installed at `C:\src\flutter`. Why: matching CI avoids version drift; a fresh machine had no Flutter.
- 2026-12-17 — Windows builds need Developer Mode on (plugin symlinks), VS 2022 Build Tools with the C++ workload, and `nuget.exe` on PATH (`flutter_tts`'s CMake fails without it). Why: each one blocked the first build on a fresh machine.
- 2026-12-17 — After installing a tool, refresh PATH in the shell (`$env:Path = Machine + User`) and delete `build\windows` if CMake already failed once. Why: stale PATH and a cached CMake configure kept the old failure.
- 2026-12-17 — `flutter run -d windows` builds and starts `ava.exe`, then can fail with "Error waiting for a debug connection"; the app itself runs. Start `build\windows\x64\runner\Debug\ava.exe` directly to check it's up. Why: seen on first run, root cause not investigated.
- 2026-12-18 — Never pin a live shop, price or tie order in `test/fixtures/lore_question_corpus.json`: it also runs against freshly fetched data as the publishing gate. Pin exact values in the unit tests, the shape of the answer there. Why: two equal-price shops listed in another order stopped the first real corpus build.
- 2026-12-18 — Read CI with `"C:\Program Files\GitHub CLI\gh.exe"` (signed in as artth02, not on PATH in older shells); a stopped corpus run keeps `questions.txt` in its `corpus-report` artifact. Why: the log only says "the question corpus fails".
- 2026-12-18 — When running test groups in parallel, give `test/core` its own `flutter test` with a `timeout`, apart from `test/domain` and `test/tool`. Why: the three in one run, beside two other test runs, hung twice after `voice_listener_test` (cause unknown; run apart they passed every time); on 2026-12-19 `test/presentation` hung the same way with three jobs at once: at most two.
- 2026-12-18 — In a `dart run` tool, start every child `dart run` before opening a database: once `sqlite3.dll` is loaded, the child can't replace it in `.dart_tool` and dies with "Cannot delete file". Same for two `flutter test` runs at once when one opens the real database: run them one after the other. Why: the corpus gate crashed on its first real run.
- 2026-12-19 — Never name a workflow-level env variable `CHANNEL` (or another name a called action's script may read): `subosito/flutter-action` takes its own channel from it. A new workflow isn't proven until it has run on GitHub. Why: `corpus-game.yml` asked for Flutter's "live" channel and could never start.
- 2026-12-19 — Before calling a lore change done, ask its new questions against a real corpus (`AVA_LORE_DB`), not only the fixture, and read the answers. Why: a passing fixture run hid "rarest ore" naming one ore, "medium fighter" read as an item name and "is size 21 m long".
