# A revision guard for a Godot host

[boundary.gd](boundary.gd) is an isolated GDScript reference for an external owner of live `Node3D` roots. [probe.gd](probe.gd) exercises the actual Maker route search, timing curves and finite ledger in a neutral test cell. The normal F5 yard never instantiates this adapter.

**Scope** — One mover at a time in a flat 30 Hz cell. The other participants are stationary footprints until the host publishes a change. The cell uses Maker yard limits, body slots, the fixed well and extra circular obstacles. There is no controller for physics impulses, crowd-wide rebooking or concurrent simulation here.

## Owner contract

Use an exclusive main-thread phase. A registered transform is a live world-space proxy in metres, with Y = 0 and identity basis. Keep proxies independent. Put visuals and animation below each proxy. Register every actor and blocker before activating it. Keep radius, scale and identity fixed until removal. No silent scene mutations, deferred activation, callback reentry or concurrent writes are allowed during admission, motion or commit.

| API | Effect and ownership |
|---|---|
| `spawn(id, root, body_slot)` | Stage a root in the tree. Body slots select the measured yard radii. Accept only a positive lifetime handle. A rejected candidate must stay outside the active world. |
| `add_obstacle(id, root, radius_m)` | Stage a circular blocker. The adapter adds mover radius and clearance. The root must be clear of all *current* bodies. A new blocker can occupy a future route, which invalidates it. |
| `despawn(handle)` | Cancel outstanding work, remove occupancy and retire this handle. The owner removes the actual root in the same exclusive phase. Reusing the ID or even the same node produces a new handle. Replace a moved or resized blocker by removing and registering it in one phase. |
| `prepare(handle, goal, action, station, sequence, duration)` | The owner checks task legality and supplies a validated stand, next ledger sequence and service ticks. A fresh planner uses current occupancy. The returned summary contains the token, revision, leg count, arrival and due tick. Empty means hold. A later proposal supersedes an unaccepted draft. |
| `admit(token)` | Recheck lifetime, revision and all live positions. A stale or superseded token cannot start motion. No receipt is issued. |
| `step(token)` | Advance exactly one accepted motion or service tick. Validate all roots and sweep the next segment against all footprints before writing the mover root. On failure check `ready`. Otherwise stop and service the invalidation. |
| `acknowledge_push(handle)` | Use instead of a motion step when the physics owner has already moved an actor. It consumes one tick only if the displacement is at most 0.048 m and the swept segment is free. Replan from the observed root. A larger or unsafe displacement needs explicit external resolution. No corrective movement occurs. |
| `ready(token)`, `matches(token, receipt)`, `finish(token)` | Check the due tick and the live destination. The host commits once with a pure approval callback that matches the exact actor, sequence, action, station and tick. Close the intent on either transaction outcome. A failed transaction grants no credit. |

The pilot's clock counts accepted 30 Hz steps and acknowledged displacements. Staging and invalidation run between ticks. Use a single cell session for each set of handles. Never serialize or reuse session-local handles, route tokens or node references across loads.

## What to invalidate

Every accepted change cancels all drafts and active movement in this cell, including partial service. No outstanding route can continue until the owner submits a new request. An unexpected move, freed node or queued deletion makes the next validation fail. If another system already forced an overlap, suspend admission and resolve it in the external owner's physics phase. The adapter never rewinds the actor or authorizes a path from stale coordinates.

For a concurrent host, invalidate the full affected reservation set before the next step. Include dependent routes, station intervals, jobs in progress and any cached grid or broad-phase candidate set. Preserve actual positions and carried goods. Restore a coherent snapshot, re-admit in deterministic order and publish the new set atomically. Use a world-scoped identity plus generation and action sequence for durable commits. **That multi-actor integration remains with the owning host.** Polling coordinates alone cannot detect an undeclared remove-and-reinsert between two identical samples.

## Reproduce

From the Maker project directory run

```sh
godot --headless --script res://host06/probe.gd
```

The owner submits the farming task for p3 using the actual yard field stand and service duration. Closing the destination invalidates a prepared route. A second blocker interrupts a walk and forces a two-leg diversion. The test introduces an external 0.032 m push, stages a sheep, removes it, moves a blocker and displaces the actor by 0.025 m precisely when the transaction would otherwise be eligible. It verifies an unchanged ledger through the invalidations and a single successful harvest after renewed service. Other cases include stale lifetimes, a freed root, an excessive displacement and a small displacement into another participant's clearance.
