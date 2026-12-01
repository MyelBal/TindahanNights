# Overnight QA, 2026-12-02

Asked for: play start to finish on fast forward, play it like a careless stranger who clicks random things and
tries to break it, find and fix bugs, resume by itself after a session limit, report by morning.

## Summary

(written last)

## Checklist

- [ ] 1. Joiner crash seen in the two-player boss run: reproduce or bound it
- [ ] 2. Fuzz every server request (wrong types, wrong phase, huge and negative numbers, strangers, repeats)
- [ ] 3. Monkey: random clicks, keys and menus in a real window, every phase, several seeds
- [ ] 4. Full playthrough on fast forward: day 1 to the finale, the ending, and on to the next town
- [ ] 5. Two players: monkey on both sides over the relay link; leave and rejoin at bad moments
- [ ] 6. Save files: missing, cut short, garbage, from an older version, quit at every phase
- [ ] 7. Sitan's entrance, goons and houses with two players (the joiner must see the same)
- [ ] 8. Final: full tests, boot check, one look at each phase on screen

## Findings

(number, what happens, how it was found, status, commit)

## Not tested
