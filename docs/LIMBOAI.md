# Optional LimboAI selector

**NEST84 NPC Maker 0.6.1 RC1 · Godot 4.8 Standard**

Run the [clean Maker project](https://github.com/SaschaSch1984/nest84-npc-maker/tree/bbf503694e493b623787b5db24bb9c2851077cc3) as supplied for the offline demo. The [built-in GDScript selector](https://github.com/SaschaSch1984/nest84-npc-maker/blob/bbf503694e493b623787b5db24bb9c2851077cc3/life/provider.gd) chooses actions by default and provides a fallback if the optional provider is unavailable.

The [LimboAI adapter](https://github.com/SaschaSch1984/nest84-npc-maker/blob/bbf503694e493b623787b5db24bb9c2851077cc3/life/tree.gd) uses a behavior tree to propose actions and a hierarchical state machine to track routine, return and regroup states. It also reports which branches ran. The host still controls movement, stock, XP and the completion ledger. No performance advantage has been demonstrated.

## Get the optional extension

| Item | Expected value |
| --- | --- |
| Upstream | [Official LimboAI v1.9.0 release](https://github.com/limbonaut/limboai/releases/tag/v1.9.0) |
| Godot variant | Standard 4.8 with the GDExtension download |
| Release asset | `limboai+v1.9.0.gdextension-4.8.zip` |
| Archive bytes | 22,272,765 |
| Archive SHA-256 | `c518d61e2d9e4e8a1224eb2f92181af6ad3f4f407948db5b584e9c1cc435da53` |

These values come from the release metadata recorded for this revision. Native extensions execute code on your machine. Check the release owner and verify the download before loading it. Run the following command beside the archive with Python 3.

```sh
python3 -c "import hashlib, pathlib; p=pathlib.Path('limboai+v1.9.0.gdextension-4.8.zip'); print(p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest())"
```

1. Stop if the size or digest differs. Verify that upstream supplies the library for your platform.
2. Make a separate copy of the clean Maker project. Extract the download outside it and copy only the upstream `addons/limboai/` subtree into that copy under `res://addons/limboai/`. Preserve notices and the `bin/` layout, including `bin/limboai.gdextension`. Keep upstream example projects and art out of the Maker.
3. Open this copy in the editor, let the filesystem scan finish, then close and reopen it. Check the editor output for extension errors. The Maker uses runtime classes and requires no autoload or editor UI.
4. Open a terminal in the copy containing `project.godot`. Replace `godot` with the path to your Godot executable if necessary. Launch the yard with the optional selector requested.

```sh
godot --path . -- --native
```

## Verify the selector

Close the demo before running the checks. The first run in each pair uses the built-in selector. The second requests LimboAI. Put the script arguments **after** the standalone `--` separator.

### Courtyard simulation

```sh
godot --headless --path . --script res://tests/life.gd
godot --headless --path . --script res://tests/life.gd -- --native
```

[tests/life.gd](https://github.com/SaschaSch1984/nest84-npc-maker/blob/bbf503694e493b623787b5db24bb9c2851077cc3/tests/life.gd) prints a line beginning with `LIFE_PROBE` followed by a JSON object. Check `native` and `calls` in that object. The control should show `false` and `0`. An active LimboAI run should show `true` and a positive call count. Compare `signature`, `all_events`, `final_state` and `receipts` between the two runs. A separate JSON summary should show `failed` equal to zero.

### Provider decisions

```sh
godot --headless --path . --script res://tests/provider_life.gd
godot --headless --path . --script res://tests/provider_life.gd -- --native
```

[tests/provider_life.gd](https://github.com/SaschaSch1984/nest84-npc-maker/blob/bbf503694e493b623787b5db24bb9c2851077cc3/tests/provider_life.gd) prints a text summary beginning with `Provider native` and ending with the error count, followed by `Branch diagnostics`. Look for `Provider native true · … · errors 0` in the optional run. This test covers 384 states and a four-actor decision load.

To save the provider report as JSON, give this script an absolute path in an existing, writable directory. Choose a **new filename** for each run. Replace the example path with your own.

```sh
godot --headless --path . --script res://tests/provider_life.gd -- --native --out=/absolute/new/provider.json
```

On Windows, an example final argument is `--out=C:/Reports/provider.json` if that directory exists. A relative path or an existing file returns exit code 2. Failure to open the file for writing returns 3. Check `native`, `calls` and `failures` in the saved report. For an active provider with no errors, expect `true`, `9504` and `0` respectively.

### Interpreting a fallback

The Linux and Windows headless parity checks cover the built-in selector only. Matching results do not prove that LimboAI loaded. A clean project can pass both probes with `--native` requested and still report `native` as `false` and zero native calls. Check the output as well as the exit code. A broken extension installation can produce engine errors before the Maker starts.

Omit `--native` to select GDScript. Godot can still load an installed extension at startup. Return to the untouched project copy to avoid loading native code entirely.

## Upstream licenses

LimboAI is provided under MIT by Serhii Snitsaruk and the LimboAI contributors. Keep the upstream `LICENSE.md` and the godot-cpp MIT notice `GODOT_CPP_LICENSE.md` with any redistributed components. The logo has its own credit to Aleksandra Snitsaruk and [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) notice in `LOGO_LICENSE.md`. Treat upstream demo art separately and inspect its attribution terms before any reuse. This source release distributes none of those components. Check [the upstream repository](https://github.com/limbonaut/limboai) and the [Godot license page](https://godotengine.org/license/) when preparing a separate distribution.
