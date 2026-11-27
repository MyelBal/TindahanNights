class_name SnapshotPacer
extends RefCounted
## Decides, every frame, whether the host sends a state snapshot and which kind. Urgent changes (a player's
## request, a phase change, a build, money you can spend) go out the same frame, exactly as before. Soft changes
## (night counters: a kill, a store hit, the countdowns) are folded into one send at most every SOFT_EVERY
## seconds, so a fight with dozens of kills a second sends about ten snapshots a second instead of sixty. Any
## send carries the whole state, so an urgent send also covers every soft change waiting.

const WAIT := 0
const SOFT := 1
const URGENT := 2
const SOFT_EVERY := 0.1

var _since_send := 0.0


## Call once a frame with the flags that are set; returns WAIT, SOFT or URGENT. The caller sends (and clears its
## flags) when it gets SOFT or URGENT. A soft change after a quiet spell goes out at once; one right after a
## send waits for SOFT_EVERY * `spread` to pass (`spread` > 1 while the link queues: LinkGovernor.snap_scale).
func decide(urgent: bool, soft: bool, delta: float, spread := 1.0) -> int:
	_since_send += delta
	if urgent:
		_since_send = 0.0
		return URGENT
	if soft and _since_send >= SOFT_EVERY * spread:
		_since_send = 0.0
		return SOFT
	return WAIT
