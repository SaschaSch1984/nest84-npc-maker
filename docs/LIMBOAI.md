# Optional LimboAI selector

Leave the source tree unchanged for the default offline demo. Godot 4.8 Standard runs [the built-in selector](../life/provider.gd) in GDScript. The [optional adapter](../life/tree.gd) builds a behavior tree and tracks routine, return and regroup states through a hierarchical state machine. This provides branch diagnostics. It gives the same host an action proposal. The host still controls movement, stock, XP and the completion ledger. There is no demonstrated performance advantage here.

## Pin and obtain separately

| Item | Expected value |
| --- | --- |
| Upstream | [Official LimboAI v1.9.0 release](https://github.com/limbonaut/limboai/releases/tag/v1.9.0) |
| Godot variant | Standard 4.8 with the GDExtension download |
| Release asset | `limboai+v1.9.0.gdextension-4.8.zip` |
| Archive bytes | 22,272,765 |
| Archive SHA-256 | `c518d61e2d9e4e8a1224eb2f92181af6ad3f4f407948db5b584e9c1cc435da53` |

The pin comes from the official release asset metadata recorded for this revision. Native extensions execute code on your machine. Check the release owner and archive before loading. For example, run this beside the downloaded file with Python 3.

```sh
python3 -c "import hashlib, pathlib; p=pathlib.Path('limboai+v1.9.0.gdextension-4.8.zip'); print(p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest())"
```

1. Stop if the size or digest differs. Verify that upstream supplies the library for your platform.
2. Make a separate copy of the clean Maker project. Extract the download outside it and copy only the upstream `addons/limboai/` subtree into that copy under `res://addons/limboai/`. Preserve notices and the `bin/` layout, including `bin/limboai.gdextension`. Keep upstream example projects and art out of the Maker.
3. Open this copy in the editor, let the filesystem scan finish, then close and reopen it. Check the editor output for extension errors. The Maker only needs runtime classes. No autoload or editor UI is required by its code.
4. In that project directory, request the optional provider after the Godot argument separator.

```sh
godot --path . -- --native
godot --headless --script res://tests/life.gd -- --native
godot --headless --script res://tests/provider_life.gd -- --native
```

Inspect `LIFE_PROBE`. With an active provider, `native` is true and `calls` is positive. Compare `signature`, `all_events`, `final_state` and `receipts` with the no-flag control. A clean project should report false and zero calls even if passed `--native`. Missing classes fall back to the script. A broken native installation may cause engine errors before the Maker starts. A zero exit code alone is insufficient.

Omit `--native` to select GDScript. Godot can still load any installed extension at startup. Return to the untouched source copy to avoid loading native code entirely.

## Upstream licenses

LimboAI is provided under MIT by Serhii Snitsaruk and the LimboAI contributors. Keep the upstream `LICENSE.md` and the godot-cpp MIT notice `GODOT_CPP_LICENSE.md` with any redistributed components. The logo has its own credit to Aleksandra Snitsaruk and [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) notice in `LOGO_LICENSE.md`. Treat upstream demo art separately and inspect its attribution terms before any reuse. This source release distributes none of those components. Check [the upstream repository](https://github.com/limbonaut/limboai) and the [Godot license page](https://godotengine.org/license/) when preparing a separate distribution.
