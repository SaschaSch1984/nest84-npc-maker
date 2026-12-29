# Source and asset provenance

This 0.6.1 candidate builds on the 0.6 RC1 preview that NEST84 / SaschaSch1984 published under the [MIT License](LICENSE). The 0.6.1 RC1 source preview is released under the same MIT license. Separately installed third-party components and user-provided materials retain their own terms. This inventory records how the demo is made.

| Component | Origin and boundaries |
| --- | --- |
| [Generator](core/generator.gd), [scheduler](core/scheduler.gd), [memory](core/knowledge.gd) and [input bridge](population/adapter.gd) | NEST84 project scripts. Synthetic syllables, names, sample jobs and local identifiers. The bridge expects caller-supplied data and mapping rules. |
| [Yard](life/sim.gd), [ledger](life/ledger.gd), [task vocabulary](life/masters.json) | Standalone fixture, invented roles, household links and local coordinates. The 32 generic master-to-task pairs come from an earlier first-party interface. They contain no individual records. |
| [Models](models/factory.gd), [rig conversion](models/native.gd) and [motion](motion/controller.gd) | Original procedural surfaces, vertex colours, bone hierarchies, weights and motion curves. The workshop exports models locally. No scanned people, external meshes, textures, animation clips or motion capture are bundled. |
| [Scenery](life/village.gd), [crowd](crowd/studio.gd), [workshop](ui/main.gd), [display language](i18n/language.gd) | Project-built geometry, materials and controls. The interface uses Godot defaults and may request locally available fonts by name. No font files, sound, video or images ship here. |
| [Example config](core/example.json), [ten input rows](population/sample.jsonl), [sixteen shape fixtures](tests/muster.json) | Synthetic test inputs maintained with this project. They contain no imported identity list. The large population is generated on demand. |
| [Host](host06/README.md), [reference planner](parity06/reference05.gd) and [tests](tests/verify.py) | First-party implementation and regression fixtures. The earlier neutral planner serves only as a control in tests. |
| [Optional bridge](life/tree.gd) | Project-authored GDScript invoking external classes by name. See [optional setup](docs/LIMBOAI.md). No plugin implementation, extension descriptor, bundled demo content or native binary. |

## Separately installed software

Godot 4.8 Standard is required to run the project. Its engine and third-party notices are available on the [official license page](https://godotengine.org/license/). If distributing an engine build later, include the notices applicable to that build. The optional test driver uses the Python standard library. Neither runtime is distributed here.

Review all user-supplied providers, datasets and exported scenes independently before redistribution. Keep generated output outside this directory.
