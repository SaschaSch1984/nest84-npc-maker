# NEST84 NPC Maker

**0.6.1 RC1 · Godot 4.8 Standard · open-source preview**

Generate a repeatable cast, adjust one character in 3D and follow a small working household through a simulated day. The demo builds its figures, animation and scenery locally from GDScript. No account, plugin, model download or network connection is needed to run it.

**Release status** — Early preview (0.6.1 RC1), released under the [MIT License](LICENSE) by NEST84 / SaschaSch1984. See the [source and asset inventory](ORIGIN.md).

## NPC AI and acknowledgements

The courtyard uses a built-in, rule-based **offline NPC AI** written in GDScript. Each actor has its own needs, knowledge, household relationships and work history. The decision scheduler and a vocabulary of 32 task categories support different roles and individual choices; the demo implements a subset of those categories. The host resolves movement, stock, experience and completed deliveries. This is game AI, not a cloud service or a language model.

**Optional integration: [LimboAI](https://github.com/limbonaut/limboai).** Our adapter can use LimboAI's behavior trees and hierarchical state machines to propose actions instead of the built-in selector. The default demo needs no plugin, and LimboAI is installed separately if you want to try it. The adapter does not replace the host's movement or accounting rules.

**A sincere thank you to Serhii Snitsaruk and all LimboAI contributors** for making their excellent MIT-licensed Godot AI framework available to the community. LimboAI is their project, not ours. No LimboAI binaries or third-party assets are bundled in this release. See the [installation guide and upstream license notices](docs/LIMBOAI.md) and [our introduction and thank-you on the LimboAI forum](https://github.com/limbonaut/limboai/discussions/490).

## Screenshots and illustrated guide

[![NPC Maker workshop: edit a generated character's appearance, profession and personality](media/en/04-workshop.jpg)](docs/npc-maker-quickstart.md)

[Read the illustrated step-by-step guide](docs/npc-maker-quickstart.md) | [Watch the 84-second walkthrough (MP4)](media/en/npc-maker-en.mp4) | [Captions (VTT)](media/en/npc-maker-en.vtt)

Captured from the public 0.6.1 RC1 project running in Godot 4.8 on Windows; the video is a guided Movie Maker recording, not a real-time performance benchmark. The guide documents the embedded Group view overlap and the separate scene workaround.

## Quickstart

1. Install Godot 4.8 Standard separately. Extract the archive to a new writable directory. Keep the directory layout intact.
2. Open the Project Manager, choose **Import** and select [project.godot](project.godot). Open the project and press **F5**. Allow the initial models to build. The default scene is [the courtyard](life/main.tscn).
3. Select an actor with **Tab** or the arrow buttons. Choose **Follow** and **Details**. Watch an actor harvest, carry and deliver grain. Check the stock and work record as each action completes.
4. Select **Workshop** to edit a character. The courtyard pauses while the workshop is open. Choose **Yard** to return.

From a terminal in this directory, launch the same scene with `godot --path .`. Use `godot --language en --path .` or `godot --language de --path .` to select the interface language at launch. German locales choose German. Other locales default to English. [Language selection](i18n/language.gd), [yard text](i18n/yard.gd) and [workshop and group labels](i18n/other.gd) are separate from profile data. Some diagnostics, role names, hobbies, numeric formatting and user-defined values retain their source language.

## Try three workflows

### Follow a day's work

The small yard contains **10 people, three sheep and one ox**. Its clock runs at 30 simulation ticks per second. It tracks local knowledge, needs, household links, training, finite supplies and deliveries. After 360 ticks the first learner can choose a trade. Pick an offer with **1–3** or defer the choice. This example birthday is local to the yard. Set generator ages independently in your configuration.

| Yard controls | Action |
| --- | --- |
| Space · T | Pause or resume · cycle 1×, 3× and 8× |
| Tab · Shift+Tab | Next or previous actor |
| F · I | Toggle follow view · show or hide details |
| S · L | Save or load the yard's single local snapshot |

Use **Save** during a walk and **Load** after a delivery to inspect replay from the saved point. The snapshot uses `user://courtyard06.bin` in this candidate's own Godot application data directory. Keep it local. It is an example of a host-owned snapshot with receipts. It is unsuitable for campaign saves or cross-version migration.

### Make a character

In the workshop, load a seed, choose a body and edit its age, appearance and clothing. Preview idle, walk and run, or grazing on an animal. Drag to rotate, use the wheel to zoom, **F** to recenter and **Space** to pause the preview.

- **Export profile** saves the current draft and the selected detail level as a standalone `model.scn` alongside the data files. Open **Folder** to find them under `user://exports/`. The manifest covers the three data payloads. Treat the generated scene as a separate output.
- **Open profile** reads a single-profile `population.json`. A manifest is a checksum and configuration record. Use the profile JSON to edit again.
- **Seed batch** generates fresh households from the applied seed. Save manual edits with the single-profile button before loading another seed.
- **Group** opens the separate detail-level and reuse demonstration. The default input has 5,000 synthetic people and three animal examples. A moving window activates at most **24** models. Use **0–3** for auto, idle, walk and run, **↑/↓** to adjust the camera, **R** for automatic travel and **Esc** to return.

### Export data without a window

Run from the project directory using a new destination. The shell examples assume Godot is on the executable search path.

```sh
godot --headless --script res://core/bulk.gd -- \
  --count 5000 --seed 84 --out "$PWD/../cast-84"
```

Read `population.json` for dictionaries, `population.csv` for a spreadsheet or `population.tres` for a trusted local Godot resource. Check them against `manifest.json`. The example creates **5,000 data records**. No set of 5,000 meshes is built or shipped.

See [configuration and replay](docs/CONFIGURATION.md) for age limits, household size, job lists, per-species counts and seed semantics. The [small configuration](core/example.json) is a starting point for your own rules.

## Developer map

| Need | Start here |
| --- | --- |
| Build a rig, animate a profile or supply your own model | [API and runnable examples](docs/API.md) |
| Project external data, schedule decisions or share memories | [Population bridge](population/adapter.gd) · [synthetic JSONL](population/sample.jsonl) · [scheduler](core/scheduler.gd) |
| Inspect the yard's multi-actor rules | [Simulation](life/sim.gd) · [traffic](life/traffic.gd) · [ledger](life/ledger.gd) |
| Integrate movement owned by an external host | [One-mover contract and probe](host06/README.md) |
| Try an optional behavior-tree selector in a separate copy | [LimboAI setup and notices](docs/LIMBOAI.md) |

Use JSON for interchange. Only load scenes, resources, extensions or snapshots from a trusted source. Keep exports and test output outside the project.

## Verification

Run quick checks from the directory containing `project.godot`.

```sh
godot --headless --fixed-fps 30 -- --test-life
godot --headless --fixed-fps 50 -- --test-ui
godot --headless --script res://host06/probe.gd
```

For the full offline regression suite, use Python 3.10+ and an unused output directory. No Python dependencies are required beyond the standard library.

```sh
python3 tests/verify.py ../maker-evidence
```

If the executable is named differently, append `--godot` and its absolute path. The suite runs the actual project entry, the workshop, generated rig round trips, movement, data validation, traffic, ledger replay, the external host and two identical 5,000-person exports. It writes local logs and generated files to the requested directory. The parity tests pin their reference inputs. Check an untouched copy before customizing them. The diagnostic `--fixed-fps` value controls simulation time only.

## What changed in 0.6.1

The [yard planner](life/traffic.gd) now reads 25 fixed direction vectors when it considers alternative places at the well. This keeps all 504 alternatives aligned with the Linux reference. A tiny difference in a reserved position previously changed a later waypoint and the distance an actor had travelled. The endpoint comparison, movement rules, receipt logic and historical test hashes are unchanged.

This candidate has a separate Godot application data directory. Start with a fresh yard. An older Windows snapshot with a well reservation can fail the exact destination check.

### Verification scope

Both checks used Godot 4.8 Standard (build `6b1d9928d`) in headless mode with the built-in selector.

- **Linux x86-64** — The full offline suite passed, including the comparison against the frozen 0.5 planner.
- **Windows** — The same planner patch passed six targeted checks on the 0.6 RC1 base. These covered startup, the simulation, the ledger, traffic, swept movement and the external host. The full suite was not run on Windows. The frozen 0.5 planner still computes its own directions and may differ in the historical comparison.

In the 5,100-tick yard replay, both platforms matched on 71,400 root positions, 249 receipts in order, 214,200 raw need values and the final state digest. At tick 1200 the same thirst value had different JSON spellings. The binary value was identical. These results apply to this replay and engine build.

## Known limits

- The default yard has 14 actors in total. The camera can leave some as data only. The group preview has a different roster and a different cap.
- The yard uses a flat, prearranged layout and finite stock. The separate host adapter supports **one mover** with stationary participants. The owning application must coordinate concurrent changes and resolve external overlap.
- The 32 task categories define a vocabulary. Only a subset is enacted by this yard. Projecting data into the bridge never replaces the live demo roster automatically.
- Batch creation and the default group import are synchronous. Large batches consume memory and can stall the interface. Staged model construction and import budgets are soft limits.
- The headless checks do not establish general platform compatibility, rendering quality, GPU performance or frame rates. No engine build, export templates or platform executables are supplied.
