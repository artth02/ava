# Draft 1 — General / Ask the Devs (the compliance question)

Short, leads with the question, minimal showcase. Post this where CIG staff
actually read — General or Ask the Devs, whichever exists currently.

---

**Title:** Overlay tools + EAC — is a separate, non-injected OS window fine?

I'm building a small local voice-command tool for SC (no game memory access,
just OS-level key injection — same category as VoiceAttack/AutoHotkey/joystick
software). I'd like to add an optional on-screen status indicator, and want to
get the anti-cheat question answered *before* I build it rather than guess.

Two things get called "overlay," with very different risk:

1. **Render-hook overlay** — hooks the game's DirectX `Present()` to draw into
   the actual frame (how ReShade works). ReShade only works on SC with a
   `dxgi.dll` rename workaround — a sign this is the category EAC actually
   watches.
2. **Separate OS-level window** — borderless, click-through, always-on-top,
   drawing *on top of* the game the same way Discord's overlay, RTSS/MSI
   Afterburner's OSD, or Steam's overlay do. No DLL injection into the SC
   process, no DirectX/WinAPI hooking, no memory reads — just another window,
   same as anything else you could alt-tab to.

What I'd build is strictly #2 — same approach as the existing
[SC Overlay](https://sc-overlay.subliminal.gg/) project.

**Question for CIG or anyone who's been through an EAC review:** is a
non-injected, non-hooking, separate transparent window fine under current
policy — same bucket as VoiceAttack's own status window or SC Overlay? Is
there a preferred way to get something like this pre-cleared rather than
shipping and hoping?

---

# Draft 2 — Tools & Resources / Community Content (the showcase)

Fuller intro, points back at Draft 1's thread for the compliance angle
instead of re-litigating it here. Post this once Draft 1 is up, and link it.

---

**Title:** A.V.A — an open-source, local voice co-pilot for the cockpit

Been building **A.V.A** — an open-source, zero-cost, fully local voice
co-pilot for the cockpit. You speak a command in English, it transcribes
on-device (whisper.cpp / sherpa-onnx, no cloud STT), classifies the intent,
resolves it against *your* keybinds, and presses the key for you. No cloud,
no telemetry, no subscription.

- **No game memory or process access, ever.** It never reads or writes SC's
  memory and never attaches to the game process.
- The only thing it does *to* the game is synthesize OS-level key events
  (`SendInput`, hardware scancodes) — functionally the same category as
  VoiceAttack, AutoHotkey, or a joystick remapper.

Right now it lives as a normal desktop window you glance at. Next up is a
small on-screen status indicator (idle / listening / processing / speaking /
command-executed) so you get feedback without alt-tabbing out — I've opened a
separate thread on the anti-cheat side of that before building it: [link to
Draft 1's thread].

Repo / more detail: [link].
