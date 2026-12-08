class_name HudRows
extends RefCounted
## The rows across the top of the night HUD, in one place: CombatHud draws the first two, and whatever shows a
## boss (StoreUi's line, FinalBossBar) starts under them. Pure, so a test can check nothing overlaps.

## On a phone: how far down the first row starts in the safe area, how far under it the wave timer sits, and
## that second row's height (the speed and skip chips beside the timer are a fingertip high).
const TOUCH_TOP := 10.0
const TIMER_DROP := 56.0
const TOUCH_ROW_H := TouchRules.TAP_MIN
## On a PC: the wave timer plate.
const PC_TIMER_Y := 74.0
const PC_TIMER_H := 30.0
const GAP_UNDER := 6.0


## The first free line under the top rows.
static func boss_top(safe_top: float, touch: bool) -> float:
	if touch:
		return safe_top + TOUCH_TOP + TIMER_DROP + TOUCH_ROW_H + GAP_UNDER
	return PC_TIMER_Y + PC_TIMER_H + GAP_UNDER
