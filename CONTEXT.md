# CONTEXT

Seed file for any further work on this project. Read this first, then follow the links
to the documents relevant to the task. Paths are relative to the project root.

## What this project is

`sanemp3` is an iPhone app (Swift, SwiftUI) that plays audio files straight from folders picked
in the Files app (nothing is copied), keeps playlists, and has a big-button player meant for
use in a car.

Its distinguishing feature is **two-button navigation with per-track resume**: the car's
physical Back / Forward media buttons both change track and seek inside a track, depending on
how they are pressed, and every track remembers its own playback position.

## How it is built

Three parts, all in this repo:

| Part | Path | What it is |
| --- | --- | --- |
| **PlayLogic** | `PlayLogic/` | Local Swift Package. Holds all playback decisions: Queue, Back / Forward press gestures, Resume Points. No UI, no audio; it drives a player only through the `PlaybackEngine` protocol. Unit tested. |
| **sanemp3** | `sanemp3/` | The real iOS app. `AppState.shared` is the single observed state object; `AVPlayerEngine` implements `PlaybackEngine` around `AVPlayer`. Uses `PlayLogic` as a local package dependency. |
| **logic_for_play_demo** | `logic_for_play_demo/` | macOS SwiftUI app that exists only to test and demo `PlayLogic` by hand. Must contain no playback rules of its own. |

Rule of thumb: a behaviour rule belongs in `PlayLogic`, never in either app. There is exactly
one copy of the library, shared by both apps.

## Documents to read

### Start here

- [AGENTS.md](AGENTS.md): working rules for this repo (language, response format, coding and
  comment style, never traverse `__linked/`). [CLAUDE.md](CLAUDE.md) only includes it.
- [LOGIC_FOR_PLAY.md](LOGIC_FOR_PLAY.md): **source of truth for playback behaviour**. Terms
  (Resume Point, Decision Window, Seek Step, gestures), settings, state machine, example
  timeline, decisions taken. If any other document disagrees with it on behaviour, this one wins.
- [sanemp3/DESIGN.md](sanemp3/DESIGN.md): how the iOS app is built (view tree, state, storage,
  theme), every screen drawn with named UI elements, and a file-by-file map. Use its
  CAPITALISED element names when talking about the UI.

- [PUSH_TO_IPHONE.md](PUSH_TO_IPHONE.md): how the app gets onto real phones with `xx iphone`
  (`iphone.sh`): detection, build and install for iOS 17+ and for older phones, requirements,
  provisioning profile, troubleshooting.

### Background and history

- [PLAN.md](PLAN.md): the original product brief for `sanemp3`: what the app should do and
  the problems hit in earlier attempts. Explains the "why" behind many features.
- [logic_for_play_demo.md](logic_for_play_demo.md): the plan for extracting `PlayLogic` and
  building the demo app, including the library's intended interface and the findings from
  reading `sanemp3`. It says `sanemp3` adopts the library "later"; per `sanemp3/DESIGN.md`
  that adoption has since happened.
- [SUGGESTED_CHANGES.md](SUGGESTED_CHANGES.md): known weaknesses in `sanemp3` that the library
  cannot fix by itself (playback engine, folder access, and so on), with file references.
  Written from a code read only; verify each point against the current code before acting.
- [CREATE_DEMO_APP.md](CREATE_DEMO_APP.md): Xcode clicks used to create the empty demo app.
  Only needed to recreate the project.

### Feature specs (plain text)

- [LOCKSCREEN.txt](LOCKSCREEN.txt): the in-app UI lock (grey overlay after inactivity) and
  the Settings tab that controls it. Not related to the iPhone's own lock screen.
- [EXTRASPACE.txt](EXTRASPACE.txt): extra bottom space in scrollable lists so the last rows
  are not hidden by the Mini Player and tab bar.
- [ReAdMe.TxT](ReAdMe.TxT): short note on which AI models and branch produced the app.

### Empty for now

- [logic_for_play_demo/DESIGN.md](logic_for_play_demo/DESIGN.md): placeholder, no content yet.

## Code entry points

- `PlayLogic/Sources/PlayLogic/PlayLogicController.swift`: the controller implementing
  `LOGIC_FOR_PLAY.md`.
- `PlayLogic/Sources/PlayLogic/PlayLogicTypes.swift`: public types and the `PlaybackEngine`
  protocol.
- `PlayLogic/Tests/PlayLogicTests/PlayLogicTests.swift`: unit tests.
- `sanemp3/sanemp3/sanemp3App.swift`, `ContentView.swift`, `AppState.swift`,
  `AVPlayerEngine.swift`: app entry, root view, state, audio.
- `logic_for_play_demo/logic_for_play_demo/logic_for_play_demo/`: demo app sources
  (`DemoModel.swift`, `DemoAudioEngine.swift`, `Controls.swift`, `TrackTable.swift`).

## Scripts

- `tests.sh`: builds `PlayLogic` and runs its unit tests (`/bin/bash tests.sh`, extra
  arguments go to `swift test`, e.g. `--filter testExampleTimeline`).
- `check.xcode_version.sh`: lists installed Xcode versions and checks for the required one.
- `check.provision.sh`: finds the built app's provisioning profile and shows when it expires.
- `refresh-provisioning-profile.sh`: clears the provisioning profiles so Xcode issues a fresh one.
- `iphone.sh`: builds `sanemp3` and installs it on connected iPhones (`xx iphone`, menu to pick
  the phone, or argument `all` / name / UDID / `--list`). Described in
  [PUSH_TO_IPHONE.md](PUSH_TO_IPHONE.md): two paths (iOS 17+ and older phones), requirements,
  provisioning, troubleshooting.
- `xx.ts`: command definitions for the `xx` task runner.

## Other things in the repo

- `World Of Goo Soundtrack (mp3)/`: sample audio files for testing.
- `*.jpg`, `provision.gif`: screenshots of device and provisioning setup steps.
- `.agents/skills/`: agent skills (`bash-scripting`, `grug`, `modal`, `popover-api`), and
  `.agents/blueprint/`. The web-oriented ones (`modal`, `popover-api`, `blueprint`) and the
  CSS / end-to-end sections of `AGENTS.md` come from a shared template and do not apply to
  this Swift project.
- `__linked/`: symlinks to other projects. Never traverse it; open it only when a task
  explicitly targets something inside.
