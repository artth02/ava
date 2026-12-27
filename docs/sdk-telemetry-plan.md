# Plan: A.V.A on the official Star Citizen SDK

Status: **partly built** (written 2026-12-18; status updated 2026-12-27).
Built: the probe (stage 1), the connection (stage 2), the Live section,
spoken questions about it, and spoken warnings including those about the
destination. Not built: commands through the service (stage 4), live place
and ship in lore answers, and the release work (stage 5, CIG's licence and
notices among it). The game database has its own
plan, `docs/corpus-auto-update-plan.md`. This one is about what is happening in
the pilot's game **right now**: reading it, answering about it, and running
commands through CIG's own service instead of key presses.

Goal: **A.V.A knows the ship, and the game confirms what A.V.A does.** "Gear is
down", not "Gear cycled". "The closest iron is on Wala", without the pilot
saying where they are.

**The design in short**

- Star Citizen 5.0 has an official local service. Apps on the same PC can read
  the game's state and trigger a list of actions.
- A.V.A uses it when the game offers it, and works as today when it doesn't.
- An action on CIG's list goes through the service. Anything else stays a key
  press, until CIG says whether that is allowed.
- Live data stays on the pilot's PC. It is never saved, logged or sent.
- Telemetry never starts an action. Only the pilot's words do.

Contents:
1. What the SDK offers
2. What CIG's terms require
3. Which commands it covers
4. Design
5. Stages, with tests and acceptance
6. How it meets the database plan
7. Risks
8. Decisions and questions for CIG
9. Active helper: state, conditions and warnings

---

## 1. What the SDK offers

Sources, read 2026-12-18: every page under
`developers.robertsspaceindustries.com` (74), and the public repositories
`cig-oss/starcitizen-sdk` and `cig-oss/sc-stardeck-plugin`.

| | |
|---|---|
| What | a gRPC server inside the game client |
| Where | `127.0.0.1:2942`, this PC only by default |
| Version | Star Citizen 5.0.0, schema `sc.game.telemetry.v1`, SDK release 5.0.4 (the only one) |
| Turned on by | the pilot, in Options › Comms, FOIP, VR & Head Tracking. **Off by default**, and actions have their own switch |
| Security | every call sends a passphrase shown in the same options. Not encrypted |
| Stability | "subject to change", with no compatibility promise between patches |

Three calls:

- **`TelemetryStream`**: a frame of game state, 20 times a second by default.
- **`ListTriggerableActions`**: the actions this game accepts, by name.
- **`TriggerGameAction`**: runs one, whatever the pilot's keybindings are, and
  says what happened: accepted, unknown, not available now, blocked by the
  game, or too soon.

What a frame carries that A.V.A can use:

| Part | Useful fields |
|---|---|
| Game | menus, loading or in game; pause menu; game mode |
| Pilot | on foot, EVA or seated; crew role; credits; health, oxygen, hunger, thirst; CrimeStat |
| Place | system, planet, moon, local place (a stable id and a display name); jurisdiction; armistice zone |
| Contract | title, giver, current objective, objectives done, time limit |
| Ship | class name ("RSI_Aurora_MR"), hull, shields per face, doors, lights, power per system, master mode, warning lights |
| Flight | landed, gear, VTOL, speed, altitude, hydrogen and quantum fuel, flight assists on or off |
| Quantum | state, spool, destination, seconds to arrival, distance left |
| Weapons | each weapon's name and readiness, decoys and noise left, gimbal lock |

**Not in it:** ship stats, items, blueprints, prices, the ship's fitted parts
(weapon names only), cargo, owned ships, the game's version or channel.

**On this PC (2026-12-20):** LIVE is 5.0.205.33738 (change 13459838), and its
`Game.log` of 2026-12-19 shows `GameTelemetryService` registered and its server
running on `127.0.0.1:2942`. The probe connected to it (stage 1's results). The
game database is still 4.10.3: the build planner sees no newer data.

---

## 2. What CIG's terms require

From the "Star Citizen Developer Terms and Licence" in both repositories. This
is a summary, not legal advice. Accepting the terms is the author's to do.

| Requirement | What it means for A.V.A |
|---|---|
| Free and non-commercial. Donations allowed, with nothing given in return | no paid features, no supporter perks |
| The developer is 18 or over, with an RSI account in good standing where one is needed | the author confirms |
| **"The player controls each action."** Only documented commands the player deliberately starts | only a recognised command runs. Whether voice counts is question 1 (section 8) |
| Telemetry **must never trigger a gameplay action** | no "deploy the gear when landing" feature, ever. One rule in code, with a test (4.5) |
| No automated gameplay, bots or prohibited macros | question 2 covers several actions from one command |
| **Don't change game files** | A.V.A never writes `user.cfg`. It shows the pilot where the option is |
| Keep telemetry on the player's device | never saved, logged or sent (4.6) |
| Say what the tool does, its limits and how it uses data, before installing; give a support and privacy contact | a page on the site, and the installer's first screen |
| Say it's independent, not endorsed by RSI or CIG | app, installer, site |
| Include the licence and notices with every copy of SDK material | the `.proto` files and the code generated from them |
| **No game artwork** is licensed by these terms | A.V.A bundles some of Star Citizen's own icons and a `star_citizen.png` (`assets/game/icons/`). Check them separately, against RSI's fan content rules |

---

## 3. Which commands it covers

Compared with the list in CIG's Stream Deck plugin (193 actions, 34 of them
emotes). The game's own `ListTriggerableActions` is the authority; stage 1
replaces this table with what it returns. A.V.A has 64 commands.

**Covered, 30** (names differ from today's binding ids in bold):

| A.V.A command | SDK action | On / off versions |
|---|---|---|
| flight_ready | **`v_flightready`** | |
| toggle_power | `v_power_toggle` | `v_power_set_on` / `_off` |
| request_atc | `v_atc_request` | |
| toggle_landing_gear | `v_toggle_landing_system` | `v_deploy_landing_system` / `v_retract_landing_system` |
| toggle_vtol | **`v_vtol_toggle`** | `v_vtol_on` / `_off` |
| toggle_wings | **`v_transform_cycle`** | `v_transform_deploy` / `_retract` |
| toggle_decoupled | **`v_ifcs_vector_decoupling_toggle`** | `_on` / `_off` |
| toggle_engines, toggle_weapons_power, toggle_shields | `v_power_toggle_thrusters`, `_weapons`, `_shields` | `v_power_set_…_on` / `_off` |
| gimbal_lock | **`v_weapon_gimbals_state_toggle`** | `…_set_locked` / `_unlocked` |
| scanning_mode | **`v_set_scan_mode`** | |
| scan_ping | **`v_invoke_ping`** | can be held for a charged ping |
| mining_mode, salvage_mode | **`v_set_mining_mode`**, **`v_set_salvage_mode`** | |
| salvage_gimbal | `v_salvage_toggle_gimbal_mode` | |
| toggle_lights | `v_lights` | `v_lights_on` / `_off` |
| toggle_night_vision | **`v_light_amplification_toggle`** | `_on` / `_off` |
| lock_doors, open_doors, close_doors | `v_lock_all_doors`, `v_open_all_doors`, `v_close_all_doors` | `v_unlock_all_doors` |
| open_mobiglas | **`mobiglas`** | |
| toggle_flashlight | **`toggle_flashlight`** | |
| open_inventory | **`pc_pit_inventory`** | |
| self_destruct, eject, emergency_exit | `v_self_destruct`, `v_eject`, `v_emergency_exit` | |
| prep_for_takeoff | `v_flightready` + `v_atc_request` | two actions: question 2 |
| quantum_mode, quantum_jump | probably `v_set_quantum_mode` and `v_toggle_qdrive_engagement` | **to verify**: today they map to the engagement and spooling bindings |

**Not covered, 34:** power balancing (10), shield facing (5), targeting (4),
decoys and noise (2), fire mode, autoland, space brake, afterburner, cruise
control, radar zoom, comms app, chat, exit seat, interaction mode, reload,
holster, grenade. CIG says the list is "limited to actions that are not used
for combat", so most of these were left out on purpose.

**Worth adding later,** since CIG offers them: helmet, visor wipe, docking
request, speed limiter, G-safe, master mode.

---

## 4. Design

### 4.1 Where it lives

```
lib/game/data/telemetry/proto/…        generated from CIG's .proto files, never hand-edited
lib/game/data/telemetry/grpc_game_telemetry.dart   the client
lib/game/domain/telemetry/
    game_telemetry.dart                interface: connection state, live state, actions
    live_state.dart                    our own small types; protobuf never leaves data/
    live_questions.dart                "how much fuel do I have?" → a field
lib/game/domain/usecases/execute_voice_command.dart   picks the route per action
lib/presentation/providers/telemetry_providers.dart
tool/telemetry/probe.dart              the read-only test (stage 1)
test/support/fake_telemetry_server.dart
```

It's all in `lib/game/`: nothing here makes sense for another game. New
packages: `grpc`, `protobuf`, and `protoc_plugin` for development. The `.proto`
files are copied in with CIG's licence and the SDK version they came from.

### 4.2 Connecting

- Only while the game runs (`GameProcessDetector`, already there) and the
  pilot has turned **Live game data** on in A.V.A (off by default).
- 5 seconds to connect. Retries after 1, 2, 4… up to 30 seconds, as CIG's own
  client does.
- **States:** off · game not running · not offered (4.x, or switched off in the
  game) · passphrase needed · passphrase refused · connected · frozen (the frame
  number stopped for 5 seconds).
- A refused passphrase is never retried. A.V.A asks for the new one.
- Only `127.0.0.1`. No remote option.
- **LIVE and PTU run the same code.** A build without the service just shows
  "not offered".

**Setup**, in the Configuration dialog: a short guide to the game's option, a
passphrase field and a **Test** button. The passphrase is encrypted with
Windows' own data protection (`CryptProtectData`, through the `win32` package
already used) and never logged. CIG's plugin can read it from the game's
profile by itself; that's a later convenience.

### 4.3 Live state without cost

Twenty frames a second must not become twenty rebuilds a second: an idle A.V.A
window draws 0 frames, and that stays.

- The client maps each frame to `LiveState` and publishes only when a value we
  use changed, rounded to what is shown (fuel to 1%, credits exact).
- Nothing on screen listens to fast values such as speed. They are read when a
  question needs them.
- A contract's details come once per revision, so the last ones are kept.
- A value is *known*, *not applicable* ("no quantum drive") or *unknown*
  (not connected, frozen). Never a default zero.

### 4.4 Answers from live data

| Question | Answer |
|---|---|
| "How much fuel do I have?" | "Hydrogen is at 62 percent, quantum at 40." |
| "What ship am I in?" | "You're flying the Gladius." |
| "Where am I?" | "At Lorville, on Hurston." |
| "How are my shields?" | "Shields are at 80 percent. The back is down to 35." |
| "How long until we arrive?" | "About two minutes, to Crusader." |
| "What's my objective?" | the contract's current objective |
| "How many credits do I have?" | "1,240,000." |
| "Is the gear down?" | "Yes, it's down." |

`LiveQuestions` runs before lore, as `ProfileQuestions` does, and only when
there is live data for it. Otherwise A.V.A says why: "I can't see your ship
yet. Turn on Game Telemetry in the game's options."

**Place.** A live location sets `LoreSession.pilotLocation`, so "closest"
answers need no "I'm at Lorville". What the pilot says wins until the live
place changes. Matching is by the place's id, then its name; the innermost
place we know is used.

**Ship.** The class name finds the ship in the database. "Is mine faster than
an Arrow?" then compares the ship being flown.

### 4.5 Commands

`ExecuteVoiceCommand` keeps every check it has: confidence, enabled commands,
duplicates. Only the last step changes. Per action:

1. Connected, actions allowed, and the action is in the game's own list →
   **the service**.
2. Otherwise → **the key press**, as today, with `FocusGuard`. What happens for
   actions CIG left out depends on question 3: one setting in code,
   `kKeysForUnlistedActions`.

`IntentSpec` gains its SDK names: one for the plain command, and one each for
on and off where they exist. **"Gear down" then means down.** Today it presses a
toggle, which raises the gear if it was already down.

What the game answers:

| Status | A.V.A says | Key press instead? |
|---|---|---|
| accepted | the confirmation (below) | |
| not available now | "I can't do that right now." | **never** |
| blocked by the game | "The game is blocking that right now." | **never** |
| too soon | nothing; it was a repeat | never |
| unknown action | | yes, if allowed, and it's logged |
| connection lost mid-call | "I lost the game. Try again." | never: it may have run |

Falling back to a key after the game said no would be going around it, so a
test forbids it.

**Confirmations tell the truth.** After an accepted action with a visible state
(gear, lights, doors, VTOL, power, gimbal), A.V.A waits up to 1.5 seconds for
the change. Seen: "Gear is coming down." Not seen: today's neutral line. Already
there: "The gear is already down", and nothing is sent.

**Nothing but a command may start an action.** The trigger call takes a
`PilotCommand`, which only the command path can create. No telemetry code can
call it, and a test checks that no frame, however odd, causes a trigger.

The details view gets a "Game service" step in place of "Win32 Injection", and
the command card shows the action where it shows keycaps today.

### 4.6 Privacy

- Live data is in memory only. Not in `pilot.sqlite`, the logs or the saved
  voice clips. Logs say "answered from live data: fuel", without the value.
- Nothing is sent anywhere. The local model (dormant today) runs on this PC.
- The player's name is never read into `LiveState`.
- Turning the switch off closes the connection and forgets everything.

---

## 5. Stages

Each one ships on its own, bumps the version, keeps `flutter analyze` clean and
the suite green.

### Stage 1. Read-only test against your game

- `tool/telemetry/probe.dart`: connects, prints the ship, place, gear, fuel and
  session state as they change, and lists the actions the game accepts. **It
  never triggers one.** It leaves out the player's name and saves only
  structure and ids: place ids, ship class names, action names →
  `reports/telemetry_probe.json`.
- You: accept CIG's terms, turn on **Game Telemetry** in the game's options, and
  run the probe from your own terminal with the passphrase in an environment
  variable (not in the chat). Sit in a ship, visit two or three places, lower
  the gear.
- **It answers:** does it accept us; do ship class names match ours; do place
  ids or names match; does the action list match section 3; what does decoding
  cost.
- **Built 2026-12-20.** Schema files from `cig-oss/starcitizen-sdk` at
  `6142464dc436`; the author accepted CIG's terms.
- **Done when** those five answers are written into this document.

**Results, 2026-12-20** (LIVE 5.0.205, Levski, a C8R Pisces Rescue, 6,443
frames):

| Question | Answer |
|---|---|
| Does it accept us? | yes |
| Ship class names | `ANVL_C8R_Pisces` is our ship id as it is. One ship tried |
| Place ids | **no match**: the game's `Nyx_Levski`, `NyxSolarSystem`, `NyxStar` are not in our data. The names "Levski" and "Nyx" are |
| Action list | 191 actions, 34 emotes; all the names in section 3's table are there, the two quantum ones included |
| Decoding cost | about 27 µs a frame of about 600 bytes |

- A ship powered off reports hydrogen 0% and shields 0%. A value is only worth
  reading once the ship is on.
- The proximity warning goes on and off over and over near the ground: a spoken
  warning needs a hold time.
- Shields report every percent while they charge.
- No game event arrived, though the pilot took a seat. To check.
- Still open: whether the temperature is the cabin's when seated. Levski read
  21 °C and breathable both ways; it takes a hostile place.

### Stage 2. A.V.A connects

*Built 2026-12-20; the settings showed "Connected" with the author's ship and
place. The idle 0 fps check is not done.* Differences from the list below:
no Test button (the status line is live), tests use a scripted source instead
of a fake server (the author's call), and the connection is open only while
something on screen shows it.

- The client, `LiveState`, settings, passphrase storage, connection states.
- Tests, against a fake server in Dart: wrong, changed and missing passphrase;
  game closed mid-stream; frozen stream; no service; an unknown new field; a
  thousand frames with no change publish nothing.
- **Done when** the dialog says "Connected · Gladius · Lorville", and an idle
  window still draws 0 frames.

### Stage 3. Live answers

- `LiveQuestions`, live place and ship, spoken forms.
- Tests: new cases in the routing and lore question corpora, with and without
  live data; every "not applicable" and "unknown".
- **Done when** "where's the closest iron?" works on LIVE without saying where
  you are. Needs the database plan's phase 1, or there are no facts to join.

### Stage 4. Commands through the service

- A spoken command is the player's own (decided 2026-12-20). **Waits for CIG's
  answer to question 2** only for commands that run several actions.
- Routes, on/off actions, statuses, confirmations, the details view.
- Tests: every covered command's route; each status; no key press after a
  refusal; no trigger from telemetry; today's behaviour unchanged when not
  connected.
- **Done when** "gear down" twice lowers it once, and says so the second time.

### Stage 5. Ready for everyone

- The terms' list (section 2): licence and notices, independence line, data
  explanation, contact, icon check.
- Guide and site text, with a yes for the site.
- **Done when** it has run on LIVE for a week.

### Every new game patch

Compare the new SDK's `.proto` files and action list with ours, regenerate, run
the probe. An unknown schema version turns live data off with "A.V.A needs an
update for this patch". Commands fall back to keys.

---

## 6. How it meets the database plan

| | Database | SDK |
|---|---|---|
| Tells A.V.A | facts about the game | what is happening now |
| Works offline, or with the game closed | yes | no |
| LIVE today | yes, data from 4.10.3 | yes, 5.0 |

- **Shared ids.** The database stores the game's own names for ships and
  places (its phase 2), so a live id finds its facts. Stage 1 runs first, to
  show which place id is needed.
- **Channel.** The SDK doesn't say LIVE or PTU. The database's
  `GameBuildProbe` (its phase 5) does.
- **Order of work:** database phase 1 → **stage 1** → database phases 2 to 4 →
  stages 2 and 3 → stage 4 once CIG answers → the rest of both.

---

## 7. Risks

| Risk | Answer |
|---|---|
| The API changes with a patch, as CIG warns | off with a clear message; keys keep working |
| CIG says chained commands aren't allowed | one command runs one action. Reading and answering are unaffected |
| CIG says no to key presses for unlisted actions | one setting turns those 34 commands off. That reaches **today's A.V.A**, so it's a decision of its own |
| Place ids don't match ours | match by name; failing that, the pilot says where they are, as today |
| Pilots don't find the game's option | the guide, and A.V.A says so when a question needs it |
| Passphrase leaks | encrypted, never logged, local only |
| Another program on port 2942 | the passphrase would reach it. A.V.A connects only while the game runs, and only on this PC |

---

## 8. Decisions and questions for CIG

**Recommended, and assumed here:**

- **S1.** Live game data is off until the pilot turns it on in both places.
- **S2.** A refused action is never retried with a key.
- **S3.** The game doesn't have to be the focused window for service actions.
  Key presses still need it: they would land in another program.
- **S4.** *Replaced 2026-12-19:* A.V.A's own warnings ("shields are low") are
  wanted. The terms seem to allow them, since they aren't actions. Design in
  section 9.

**Questions for CIG** (yours to send; get the answers in writing):

1. Does a spoken command count as one the player "deliberately initiates"
   under section 4 of the Developer Terms? *Decided by the author on
   2026-12-20: yes, it is the player sending it. Not asked of CIG.*
2. Can a single command from the player trigger several listed actions in a
   row, such as raising the landing gear and turning off the lights?
3. For actions that aren't on your list, may an app press the player's own
   assigned key when the player gives a command? Examples are launching
   countermeasures or changing targets.

4. May an app warn the player by voice about what telemetry reports (low
   shields, conditions past the armor's rating), when it takes no action in
   the game?

Send these with the game-file questions in the database plan (its D8).

---

## 9. Active helper: state, conditions and warnings

Added 2026-12-19. A.V.A tells the pilot how their ship and armor are doing,
what the conditions are where they land, and warns when they're at risk.

### 9.1 Two sources

| | `Game.log` (LIVE 5.0) | SDK (LIVE 5.0) |
|---|---|---|
| Worn armor | pieces attached, by class name and slot | not in it |
| Ship | which one (the ship's chat channel join) | class, hull, shields, fuel, gear, doors, power |
| Conditions | none seen | temperature, radiation, breathable air, pressure, gravity |
| Pilot | injuries (body part, tier), incapacitation | health, oxygen, hunger, thirst |
| Notifications | low fuel, armistice, jurisdiction, monitored space | armistice, jurisdiction |

Seen in the author's LIVE logs: of 418 class names attached to an `Armor_*`
port, 411 appear in the built game data (4.10.3). A text match, so an upper
bound. The 5.0 log of 2026-12-19 still has armor attach, notification and
channel join lines.

### 9.2 What the pilot can ask

| Question | Answer from | Needs the SDK |
|---|---|---|
| "What armor am I wearing?", "What can it take?" | log + armor ratings (`simulateGear`) | no |
| "What ship am I in?", "What's on it?" | log + Hangar and database | no |
| "How's my ship?" (hull, shields, fuel, gear) | SDK | yes |
| "What are the conditions here?" | SDK | yes |
| "Can I take my helmet off?" | SDK + worn armor | yes |

On landing A.V.A can read the conditions out by itself, with its own switch.

### 9.3 Warnings

`source → what's true now → rules → warning (voice and toast)`. Rules are plain
code, not an LLM. Each warning has its own switch, hysteresis and a cooldown.

- From the log: injury, incapacitation, low fuel.
- From the SDK: temperature or radiation past the armor's rating, no air and no
  helmet, vitals dropping, incoming missile, shields or hull low.
- A.V.A warns when something is wrong and **never says the pilot is safe**.
- A value it doesn't know raises no warning, and a question about it says so.

### 9.4 Not yet known

- The SDK calls its temperature "outside the player's suit". Whether that is the
  cabin's when the pilot sits in a ship is for stage 1 to show.
- Armor taken off **is** recorded (tried 2026-12-20, a helmet): not as a
  detach but as `<StoreItem>`, with the piece's class and instance id. A reader
  needs both lines. A swap (arms) writes the store of the old piece, then the
  new one's attach. Putting on writes a placeholder first
  (`Inventory_LocalAttach_Item`, `Status[local]`): read only
  `Status[persistent]`. Dropping a piece or dying: not tried.
- Attach and store lines name the player; the login line names the pilot's
  character, and only those are read. A new undersuit starts the outfit over.
- Log lines change between patches: an unreadable one means "unknown".
- Warning **before** landing needs planet climate data, which the database
  doesn't have as far as we know.
- Whether RSI's rules say anything about reading `Game.log`.

### 9.5 Privacy

The log holds the player's name and other players' names. Only the matched
facts are kept, in memory, as in 4.6. No line is stored or copied into A.V.A's
logs.

### 9.6 Stages

- **A. Log reader:** worn armor, current ship, injuries, low fuel; the
  questions and warnings built on them. Starts by settling 9.4's log questions.
  **Done when** "what armor am I wearing?" is right after a suit change.
- **B.** Stage 1's probe also records the environment values inside and outside
  a ship.
- **C.** Conditions and SDK warnings, after stage 3.

### 9.7 Spoken warnings: what she says

Approved 2026-12-20. The first table is built (not yet tried in the game,
speech delay not measured); the destination table was built later, in
1.119.0. **Now** cuts in over anything, **Soon** waits
for a quiet moment, **Off** is not said unless the pilot turns it on. One
"Spoken warnings" switch, off by default; each warning also shows in the chat.
A problem is said once, and again only after it cleared and came back; several
at once are one line, worst first. The percentages are ours (`live_focus.dart`).

**Around the pilot** (built first)

| When | Line | Priority |
|---|---|---|
| Missile lamp | "Missile." | Now |
| Incoming fire lamp | "Taking fire." (once per fight) | Now |
| Shields under 25%, then 0 | "Shields at 20 percent." / "Shields down." | Now |
| Hull under 60%, then 30% | "Hull at 55 percent." / "Hull critical." | Now |
| Flares or noise at a quarter, then none | "Flares low." / "Out of flares." | Soon |
| Unbreathable air and no helmet, on foot | "No air. Helmet." | Now |
| Colder or hotter than the worn armor takes, on foot | "Too cold for your armor: minus 80." | Soon |
| Radiation appears | "Radiation here." | Soon |
| Oxygen under 50%, then 25% | "Oxygen at 45 percent." / "Oxygen critical." | Soon, then Now |
| Health under 60%, then 30% | "Health at 55 percent." / "Health critical." | Soon, then Now |
| Hunger or thirst under 30% | "You need water." | Soon |
| Hydrogen or quantum under 25%, then 10% | "Hydrogen at 24 percent." | Soon |
| A system lamp at a major fault | "Cooling fault." | Soon |
| Minor faults, proximity, gravity, pressure | screen only | Off |
| Quantum trip over 30 s starts (1.123.0) | "ETA 2 minutes to Crusader." | Soon |
| Quantum trip over 60 s, 10 s left (1.123.0) | "Arriving in 10 seconds." | Now |
| Contract under 5 minutes | | Off |
| CrimeStat goes up (not read yet) | "CrimeStat 2." | Soon |
| Intoxication (not read yet) | "You're intoxicated." | Off |

Downed, died and respawned are not said: they reset all warnings. Armor and
helmet rules need the worn gear from `Game.log`; unknown gear raises nothing.

**About the destination** (built, 1.119.0, not tried in game; said while lining up the jump
— or once under way if that was missed — as one message of at most three short sentences,
once per destination. All Soon: it waits for a quiet moment)

| Destination | Line | Priority |
|---|---|---|
| Held by an outlaw gang | "Ruin Station is Rough & Ready territory." | Soon |
| No local law | "No law at Monox." | Soon |
| Policed, and the pilot has a CrimeStat | "You're wanted, and Lorville is policed." | Soon |
| Another system | "That takes you to Monox, in Pyro, unclaimed space." (a system itself: "That takes you into Pyro, unclaimed space.") | Soon |
| Bad air | "Monox air is deadly. Helmet on." | Soon |
| Very hot or cold | "Calliope is cold. Check your armor." | Soon |
| Storms or other dangers | "Pyro I has violent storms." | Soon |
| Quantum fuel low | "Quantum fuel at 20 percent." | Now |
| Damaged hull and no law there | "Hull at 50, and no law there." | Soon |
| No hospital at or near it | "No hospital near there." | Off |

- Law comes from the star map's `jurisdiction` (inherited from the parent
  place), which the game database doesn't store yet. Hospitals:
  `respawn_location_type`.
- There is no climate data: hazards are a short hand-written list that travels
  with the prices, like `sc_places.json`.
- "Outlaw" is our judgment. The pilot's standing with a gang and other players
  are unknown.
- A destination the game doesn't name, or the file doesn't know, raises nothing.
  Not yet tried: whether the game's names match the file's.
- **What was built differs from the table:** the facts are in
  `assets/game/data/sc_destinations.json` (`tool/lore/build_destinations.dart`:
  the star map's `jurisdiction` joined to a hand-written hazard list taken only
  from `sc_places.json`'s own lines), bundled with the app, not in the game
  database and not yet travelling with the prices. Only the star map's places
  and the guide's named bodies are known (~110); an outpost of Stanton or an
  unlisted Pyro place says nothing. "Quantum fuel low" is not repeated here (the
  fuel warning already says it) and "No hospital" (Off) is not built. Bad air
  reads "has bad air" for every such place, deadly or not. Citizens For
  Prosperity, People's Alliance and similar hold "local law": nothing is said.
  Stanton counts as policed; Pyro and Nyx as no law unless a place says otherwise.

---

## 10. The Live section

Proposed 2026-12-20 and built since; the screen is now bars rather than
the cards below (`CLAUDE.md`, "Live game data"). A main page section (`HomeSection.live`), the
fifth circle in the dock: Hangar · Assistant · **Live** · Loadout · Logs. The
Hangar is what the pilot owns; Live is what is happening now.

| Card | Shows | Source |
|---|---|---|
| Header | ship, landed, gear, doors, lights, connection state | SDK |
| Warnings | missile, incoming fire, proximity, a failing system | SDK |
| Ship | hull, shields by face, hydrogen, quantum fuel, weapons ready, flares and noise | SDK |
| Where | place, jurisdiction, armistice, temperature, air, pressure, gravity, radiation | SDK |
| You | health, oxygen, hunger, thirst, seat | SDK |
| Wearing | each armor piece, and what the set can take (`simulateGear`) | `Game.log` |
| Trip and contract | destination, time to arrival; current objective, time left | SDK |

**Rules**

- A ship powered off reads "Powered off", not 0% fuel and shields.
- A warning stays at least 3 seconds; the strip is gone when there is none.
- Unknown is a dash. Game closed or telemetry off: the section says which, and
  how to turn it on.
- Redraws only when a value on screen changes (4.3): idle stays at 0 fps.
- Nothing is stored (4.6), and nothing here starts an action.

**Not on it:** other players in the ship, fitted components, crafted quality.
Neither source reports them.

**Build order**

1. The connection and its settings (stage 2). *Done when* the settings say
   "Connected" with the ship and place.
2. The section with the SDK cards. *Done when* it follows a short flight.
   *Built 2026-12-20, not yet tried on a flight. With five circles the dock's
   open section is now in the middle, two on each side.*
3. The log reader and the Wearing card (9.6 A). *Done when* taking the helmet
   *(built 2026-12-20; reads the current armor from the real log, not yet
   watched live. Injuries, low fuel and the ship from the log are not done)*
   off shows on screen.
4. Spoken questions about it (stage 3). *Built 2026-12-20, not yet tried by
   voice. Spoken ones need the call word. The live place and ship do not yet
   feed lore answers ("closest iron"), and credits are not answered.*
5. Spoken warnings (9.3).
