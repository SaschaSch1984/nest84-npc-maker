# NPC Maker API

These examples use Godot 4.8 Standard with the default GDScript implementation. Paths start at the project containing `project.godot`. The [configuration guide](CONFIGURATION.md) covers batch options, seeds and file formats.

## Generate, edit and animate one person

Save this example as `res://example.gd`. Run `godot --headless --script res://example.gd` from the project directory. It advances a built-in skeleton for one simulated second, then frees the actor. To see the same motion in a scene, parent the actor under a visible `Node3D` and perform the step in `_process(delta)`.

```gdscript
extends SceneTree

func _initialize():
    call_deferred("_demo")

func _demo():
    var rules = preload("res://core/generator.gd").new()
    var person = rules.generate(1, 84)[0]
    person.species = "human"
    person.lineage = "fox"
    person.aspect = 1
    person.climate = "cold"
    person.cloth = "36677a"
    person.age = 37
    person.profession_id = "Weberei"
    rules.sync_role(person)
    if not rules.validate(person):
        printerr(rules.error)
        quit(1)
        return
    var factory = preload("res://models/factory.gd").new()
    var actor = factory.build_rig(person, false)
    root.add_child(actor)
    var motion = preload("res://motion/controller.gd").new()
    if not motion.bind(actor) or not motion.set_gait("walk"):
        actor.free()
        quit(1)
        return
    for frame in 60:
        actor.translate_object_local(Vector3.BACK * motion.step(1.0 / 60.0))
    print(person.id, "  ", person.task_kind, "  ", actor.position)
    actor.free()
    quit()
```

### Generator contract

Create a generator per rule set. `load_config(absolute_path)` returns a boolean. Success replaces `cfg` with defaults plus overrides. Failure preserves the previous configuration. Read `error` immediately after a failure.

| Method | Contract |
| --- | --- |
| `generate(count, seed)` | Returns an array of people grouped by household. Zero people gives an empty array, as does invalid input. Check `error`. |
| `animal(kind, index, seed)` | Returns one `ox`, `sheep` or `deer` dictionary, or an empty dictionary on error. Use distinct indices 0–999999 per kind and seed. Herds use blocks of eight indices. |
| `sync_role(row)` | Updates derived fields in place after edits. Recomputes stage, work, master, class status, shares, rig, animation profile and animal roles. Unsupported jobs may reset to the first configured job. |
| `validate(row)` | Checks the profile against these rules, including consistency of derived fields. |
| `validate_batch(rows, allow_external=false)` | Also checks unique IDs and parent links. Passing true permits missing parents. Parents present in the batch must still satisfy household and age constraints. |
| `save_batch(rows, absolute_outdir)` | Validates and writes the four batch files. Only a single-row export permits absent parents. Returns a boolean and sets `error` on failure. |

Start from a generated `nest84.profile/1` dictionary to preserve all required keys. Use `duplicate(true)` for independent edits. Stable references use `id` and `household_id`. Only `family_role = "offspring"` takes two distinct parent IDs, `parent_a` and `parent_b`. Both parents must be people in the same household, at least `adult_age` years older. Offspring can be adults. Other family roles are `member` and `partner`.

| Editable group | Values |
| --- | --- |
| Body | `species` is `human` or `sylvan` for people. `sex` is `f` or `m`. `body` scales width from 0.8–1.2, `height` scales stature from 0.85–1.15. |
| Appearance | `skin`, `hair`, `cloth`, `accent` use six RGB hex digits without a prefix. `hair_style` 0–3, optional humanoid `face_style` 0–3, `outfit` 0–2. |
| Optional form | `woodelf` uses `sylvan`. `dwarf`, `orc`, `fox`, `cat`, `dragon` and `demon` use `human`. Set `lineage` before `aspect` 0–2. Remove both keys to return to the base form. |
| Climate | Optional `climate` for people accepts `temperate`, `cold`, `hot` and `wet`. |
| Personality | Integer values 0–100 for `courage`, `diligence`, `sociability`, `curiosity`, `empathy`, `ambition` and `role_share`. |

For a repeatable range of appearances, call `preload("res://core/heritage.gd").neutral(row, index)` and then `rules.sync_role(row)`. For animals, start from `animal()` to get species-specific age, coat and herd data. Adult oxen take the draught role. Other oxen and sheep use the flock role. Deer are wild. Animal combat classes and human jobs stay empty.

## Models and detail levels

Use the main thread for node creation. Built-in actors use metres, +Y up, +Z forward (`Vector3.BACK` in Godot). `build(row, simple)` returns a joint tree under `Frame`. `build_rig(row, simple)` converts that tree into `Rig` (Skeleton3D), `Rig/Surface` and an `AnimationPlayer`. Pass false for near detail (LOD 0) or true for far detail (LOD 1). The caller owns the returned node.

The motion controller takes manual control of the player. Use one controller per actor. `set_gait` accepts `idle`, `walk`, `run` and, for animals, `graze`. `step(delta)` advances the pose by up to 0.25 seconds and returns forward travel in metres. Apply travel once through your movement system. For a compatible LOD replacement, build from the same row, bind a fresh controller and check `restore(old_controller.capture())`. Keep the world transform separately. The yard drives its own poses from simulated paths.

### Replacing a model

Register a callable using `factory.set_provider("biped.v1", make_actor)`. Other slots are `ox.v1`, `sheep.v1` and `deer.v1`. Pass an empty `Callable()` to clear a slot. The provider receives a deep copy of the row and a boolean `simple`. Return a fresh, unparented `Node3D` or null to use the built-in generator.

- Set root metadata `rig_id` and integer `lod` to match the request. Set `center_m` and `extent_m` to finite Vector3 values with all extent components positive. Supply positive finite `height_m`, `triangles` and `stride_m`.
- Add a direct child `AnimationPlayer` with positive-length `idle` and `walk` clips. Animals also need `graze`. An incompatible unparented result is freed and replaced with the default.
- These checks cover `build()`. Native conversion additionally requires the built-in `Frame` hierarchy. The controller needs the matching leg bones, `motion_v2` metadata and `run` clip. Use your own playback for a different skeleton. The yard pool has a separate construction path.

## Decisions and memory

Save as `res://decision.gd` and run `godot --headless --script res://decision.gd`. One person has a temporary observation. The host checks it before accepting a drink request.

```gdscript
extends SceneTree

func _initialize():
    var gen = preload("res://core/generator.gd").new()
    var rows = gen.generate(1, 84)
    var owner = rows[0].id
    var memory = preload("res://core/knowledge.gd").new()
    var queue = preload("res://core/scheduler.gd").new(gen)
    if not queue.register(rows) or not memory.observe(owner, "water", "well", "sight", 1, 2):
        quit(1)
        return
    queue.set_near([owner])
    var context = func(_id, _near): return {"hour": 12, "thirst": 0.9}
    var allowed = func(intent):
        return intent.action == "drink" and not memory.recall(
            intent.id, "water", intent.turn_slot).is_empty()
    var accept = func(intent):
        print(intent.request_id, "  ", intent.action)
        return true
    for slot in [1, 2, 3]:
        print(queue.step(slot, context, allowed, accept).decisions)
    quit()
```

Expect decision counts 1, 1, 0. The final observation has expired. This sample only prints accepted requests. A game host owns the action, its authorization and any durable effects.

- `register(rows)` validates and copies profiles, clearing scheduling state. Every ID starts distant. `set_near(ids)` replaces the high-frequency set. Use increasing nonnegative integer slots. The defaults examine at most 32 entries per `step` call, rotating through both groups. Near and distant cadence are one and four slots. An examined entry can be skipped or rejected. The report separates `near_examined`, `distant_examined`, total `examined` and accepted `decisions`.
- `context(id, near)` returns a dictionary. Priority runs from `danger`, `injured` and `severe_weather` to `thirst`, `hunger`, `fatigue` (0–1, urgent at 0.8), then human sleep (`hour` in [0,24), before 6 or from 22), herd response and regular shifts. Boolean controls include `herd_separated`, `harnessed`, `handler_ready`, `shepherd_call` and `role_shift_active`. Omit the hour to skip night checks.
- Validation and submission each receive a copy of the `nest84.intent/1` dictionary and must explicitly return true for acceptance. Inspect `id`, `turn_slot`, `request_id` (`<id>:<slot>`), `region_id`, `master_id`, `profession_id`, `combat_class`, `task_kind`, `action` and `reason`. Deduplicate requests at the host. A rejected request consumes cadence. Only accepted `role` and `individual` turns advance the percentage carry. At 75%, the regular cycle begins with three role turns and one individual turn.
- Optional `queue.role_adapter` receives profile and context copies plus the slot for a person with a master on a regular role turn. Return an action identifier up to 48 characters. Invalid selections fall back to the mapped task. Host checks always apply.
- `observe(owner, topic, fact, source, slot, ttl=0)` accepts facts up to 384 characters. Updates need a later slot. Each owner keeps 12 topics by default with oldest insertion evicted first. Zero TTL lasts until replacement, eviction or `forget(owner)`. `recall` returns a copy or `{}`. `share(from, to, topic, slot, allowed)` requires permission from `allowed(from, to, topic)` and preserves expiry.

## External population bridge

Use [sample.jsonl](../population/sample.jsonl) for the line-oriented input format. Each nonblank line contains one object. Keep bulk-export arrays on the generator path. Run this as a third SceneTree script.

```gdscript
extends SceneTree

func _initialize():
    var bridge = preload("res://population/adapter.gd").new()
    bridge.allow_fallback = false
    bridge.species_map = {"willow": "sylvan"}
    bridge.master_tasks = {"sewing": "sew", "baking": "bake"}
    if not bridge.load_jsonl("res://population/sample.jsonl"):
        printerr(bridge.error)
        quit(1)
        return
    var queue = bridge.scheduler()
    print(bridge.stats())
    print(bridge.row("unit00").task_kind)
    quit(0 if queue != null else 1)
```

| Input | Requirements |
| --- | --- |
| Identity | Unique `id`, `household_id`, `race`, `sex`, integer `age` and matching `life_stage`. For people the five configurable `boundaries` default to [6, 13, 18, 26, 65], starting `child`, `adolescent`, `young_adult`, `adult` and `elder` after the initial `toddler` stage. Animals use their own three-stage bands. |
| Role | People need `profession_id`. `master_id` is optional. `combat_active` is a required boolean and true requires `combat_class`. Minors and animals have no class. Animals have no human profession or master. |
| Development | `personality` contains the six traits as fractions 0–1. `progression.role_share` and `progression.individual_share` must sum to 1 in whole percentage steps. |
| Connections | Optional `relationships` array of up to 256 objects with `type` and `target_id`. References must resolve within the input and point to another individual. |

Set `seed`, `species_map`, `master_tasks` and region-to-climate `climates` before loading. Unmapped races default to a flagged human fallback unless disabled. Limits are 32 MiB, 20,000 rows and 65,536 characters per record. Keep `rows` and `row(id)` read-only. They use `nest84.projection/1` with the original stage and lineage retained. Use `source(id)` or `source_line(id)` for the full input. Create a fresh scheduler through the bridge for its validation rules.

`bridge.memory()` creates a new knowledge store. `bridge.progression()` creates a human progression ledger. Pass `accept({"id": id, "sequence": seq, "xp": 4}, approve)` only after a host-approved completion. The approval callable receives a receipt copy. Use increasing nonnegative integer sequences per person and 1–10,000 XP per receipt. `totals(id)` includes role and individual points plus the rounding carry. Host persistence can use `snapshot()` and `restore(saved)`.

For paced preparation use `population/import05.gd`. Call `begin(path, existing_bridge)`, then `pump(3000, 48)` once per frame while `phase == Phase.READING`. Replace the old bridge only with a successful `take()` at `Phase.READY`. On failure keep the old bridge and inspect `error`. The time target in microseconds is soft. One line or finalization can overrun it.

## Minimal yard host

Attach this script to an untransformed `Node3D` with a current `Camera3D` child of that name. Add a directional light. The script constructs the neutral yard, holds the clock during initial model preparation and uses a fixed 30 Hz simulation with interpolated presentation.

```gdscript
extends Node3D

const Sim = preload("res://life/sim.gd")
const View = preload("res://life/view.gd")
var sim = Sim.new()
var view
var fraction := 0.0
var starting := true

func _ready():
    add_child(preload("res://life/village.gd").new().build())
    $Camera3D.position = Vector3(0, 10, 14)
    $Camera3D.look_at(Vector3.ZERO)
    sim.setup(self, false)
    view = View.new(self, $Camera3D)

func _process(delta):
    if starting:
        view.sync(sim, 0.0)
        starting = view.building > 0
        return
    fraction += minf(delta, 0.25) * Sim.HZ
    var ticks := floori(fraction)
    fraction -= ticks
    sim.advance(ticks)
    view.sync(sim, fraction)

func _exit_tree():
    view.close()
    sim.close()
```

The fixture owns ten people, three sheep and one ox. `sim.sample(id, fraction)` provides the current path sample. View selection begins at 17.5 m, switches to near below 16.5 m and to far at 18.5 m. The view also checks camera framing, admits models within 25 m and drops them beyond 27 m. Its 1,900 µs build slice is a soft target. Offscreen agents continue as data. For data-only simulation omit the village and view.

The yard owns movement for its entire roster. Read `sim.sample(id, fraction).pos` for current coordinates. The stored actor position can still be the route origin. An accepted request reserves a route and station. Goods and XP change only when the completion ledger validates arrival, deadline, sequence, role, stock and cargo. Use `sim.offers()` after tick 360 and `sim.choose(job)` for the optional training choice. The household remains intact while a choice is pending.

The separate external host probe covers one mover with stationary participants. Give each body one movement owner. If you embed the yard rules in another game, commit each completion once under a durable world, actor and sequence key. Sending a second grant for a local receipt would duplicate the payout.

Use `sim.encode()` for a local `nest84.courtyard/2` snapshot. Call `load_blob(bytes)` on a freshly set up instance at tick zero. Only swap it into use on success. Close and discard a failed candidate. Keep these snapshots local and trusted. Loading the population bridge leaves the yard roster unchanged.
