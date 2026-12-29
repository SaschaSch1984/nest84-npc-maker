# Configuring a population

Run the following commands in the directory containing `project.godot`. Use a Godot 4.8 Standard executable on your path. These shell examples write into fresh sibling directories. Change the output path on each run.

```sh
godot --headless --script res://core/bulk.gd -- \
  --count 5000 --seed 84 --out "$PWD/../npc-batch"

godot --headless --script res://core/bulk.gd -- \
  --count 32 --animals 2 --seed 84 \
  --config "$PWD/core/example.json" --out "$PWD/../npc-small"
```

The first run produces 5,000 people as data. The second produces 38 records including two oxen, two sheep and two deer. Both runs leave the live yard roster unchanged. To inspect one person in the workshop, export with `--count 1` and open `population.json`.

## Command line

Put generator options after the standalone `--`. Use one value per option and each option at most once. `--help` prints usage. Invalid input or a failed export exits with code 2.

| Option | Default | Meaning |
| --- | --- | --- |
| `--out` | required | Absolute path to a fresh directory. The writer stages files beside this path and renames the completed directory. Files and nonempty directories at the target are refused. |
| `--count` | 5000 | Number of people, including children. Zero is valid for animals only. |
| `--animals` | 0 | Number of individuals **per** animal species. |
| `--seed` | 84 | Integer from −2147483647 to 2147483647. |
| `--config` | built-in defaults | Absolute path to a UTF-8 JSON object. |

Counts are nonnegative integers. The total (`count + 3 × animals`) must be 1–100,000. The generator builds the entire batch in memory. Start small when testing a new configuration.

## Rules

A configuration replaces selected top-level defaults. Unknown keys fail validation. Lists and the entire `animal_ages` object replace their defaults as units. [The supplied configuration](../core/example.json) shows every key. A smaller example follows.

```json
{
  "adult_age": 21,
  "household_size": 3,
  "role_share": 65,
  "professions": ["Weberei", "Backstube", "Orchard"],
  "classes": []
}
```

| Key | Default | Accepted values and effect |
| --- | --- | --- |
| `adult_age` | 18 | Integer 2–500. First adult year. |
| `elder_age` | 65 | Integer 2–999. First elder year. |
| `max_age` | 92 | Integer 3–1000. Inclusive upper age. |
| `household_size` | 5 | Integer 1–12. Upper bound on members per generated household. The final household can be shorter. |
| `masters` | true | Boolean. Enables task-specific role IDs on people with recognized professions. |
| `role_share` | 75 | Integer 0–100. The remaining percentage goes to individual decisions. |
| `professions` | 32 labels | 1–128 distinct strings. Spelling selects the built-in task. |
| `classes` | 8 labels | 0–128 distinct strings. An empty list disables class assignment. |
| `animal_ages` | see below | All three species, each with integer `[adult, elder, maximum]`. |

Every age band requires `adult < elder <= maximum`. Animal adulthood may start at 1. The default arrays are `ox [3,15,24]`, `sheep [2,10,16]` and `deer [2,13,22]`. Before adulthood a profile has stage `child`. People in this stage learn and have no combat class. Ages here apply to the generator. External JSONL imports and the fixed yard example have their own age rules.

Keep labels nonempty and reserve `Lernen` for learning. [Generator.BASE.professions and TASKS](../core/generator.gd) define the default mapping in matching order. In the example, `Weberei` selects `weave` and `Backstube` selects `bake`. A custom label such as `Orchard` is kept as the profession and receives generic `work`. Turning off masters clears the master ID and the default scheduler also proposes generic work for adult role turns. The 32 labels provide a task vocabulary. A host must supply behavior for any task it accepts.

## Output and replay

| File | How to use it |
| --- | --- |
| `population.json` | UTF-8 array of flat `nest84.profile/1` dictionaries. Keep the matching configuration when revalidating. |
| `population.csv` | Semicolon-delimited UTF-8, header with `id` first, then the remaining keys sorted. Read identifiers and RGB codes as text. |
| `population.tres` | Godot Resource. For trusted local exports, read `get_meta("rows")` and `get_meta("schema_version")`. |
| `manifest.json` | Schema version, total count, effective configuration and SHA-256 of each of the other three files. |

Record the command, engine build and source revision alongside the manifest. The same seed, rules and counts reproduce a batch on the same build. Each entity and household has its own random stream. IDs follow `n84.<kind>.<seed>.<six-digit-index>`, for example `n84.person.84.000000`. Names may repeat. Changing rules can change a person while keeping the same ID. Assign distinct seeds or separate namespaces before merging batches.

The writer expects identical keys on every row and scalar strings, booleans or finite numbers. In a mixed batch, keep optional fields consistent or export separate compatible sets. Text keys and values allow up to 128 characters. Avoid leading or trailing whitespace, control characters, DEL and initial `=`, `@`, `+` or `-` including their full-width forms. Use the [API guide](API.md) for per-character edits, model generation and the separate JSONL import contract.
