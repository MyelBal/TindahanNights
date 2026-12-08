# Tindahan Nights: how to win the month (strategy guide)

1. Days 1-3: serve fast, restock from the closing screen every night, buy nothing big. Dale (₱1500) on day 4-6.
2. Nights 1-5: Turret + Albularyo on the near lanes, an Asin Shrine where lanes meet; add a Cannon on day 2.
3. Flyers arrive in wave 5 of every night from night 2: keep one Turret or Albularyo near the store (cannons miss them).
4. Night 6 is the Kapre Lord: two upgraded Cannons and a Bakod on his lane; save ₱600 the day before.
5. Osev (₱5000) by day 8-10: the act 2 gate needs it by night 15, and each tier pays more per customer.
6. One forest branch early (lot ₱700, ₱90 a morning): it pays for itself in 8 days; a second only before day 11.
7. Guns: SMG first (₱350), then the Rifle for brutes and bosses; Barong vest (₱300) before night 6.
8. Night 15 is the Aswang: Kampanaryo stuns + Lechon Pit burn; PureG (₱10000) by about day 14 (act 3 gate: night 23).
9. SN Save No (₱20000) opens on day 22: a careful couple buys it that morning; start saving from day 16.
10. Split: one serves and counts change, the other restocks and calls the shutter on aswangs; swap at night.

The ten lines above are the short version. The rest explains them, with the numbers they come from.

## Where the numbers come from

`game/tests/sim_economy.gd` plays the 24 days of the barangay campaign on the game's own rule functions:
the real day loop (StoreRules: customers, patience, payment, aswang shutter, restocking from the bodega),
the real restock suggestion and bulk order, the real tier prices and reputation gates (StoreTiers), and the
real night spawn queue (WaveDirector) paid out with the real bounties (StoreRules.night_kill). Two serving
bots play the day:

| | Efficient couple | Average couple |
|---|---|---|
| Time per action (take an item, hand over, take payment) | 0.8 s | 1.6 s |
| Wrong change / wrong e-wallet call | 2% | 10% |
| Night spending (towers, repairs) | 35% of the night's bounty | 55% |
| Gear spending (guns, skills, pets, vehicles) | 25% of each day's profit | 35% |

Run it: `godot --headless --path game -s res://tests/sim_economy.gd [-- --skill=efficient --seed=7]`.
It leaves out chapter rewards, branches, pet perks and forest coins, so a real couple earns a little more.

### Tier prices (round 6)

At the old prices (Dale 1500, Osev 4000, PureG 5500, SN Save No 7000) the efficient couple owned the top store
on **day 10** and the average couple on **day 12**, with two weeks of money and nothing to save for. Now:

| Tier | Price | Reputation | Efficient couple buys it | Average couple buys it |
|---|---|---|---|---|
| Dale | ₱1500 | 55 | day 4-5 | day 2-6 |
| Osev | ₱5000 | 65 | day 8 | day 9-10 |
| PureG | ₱10000 | 72 | day 11-12 | day 14-16 |
| SN Save No | ₱20000, from day 22 | 80 | **day 22** (5 of 5 seeds) | **day 23-24** (3 of 5 seeds; see below) |

(Seeds 7, 11, 23, 31, 43; re-run on 2026-12-02 after the early bosses left the calendar nights.) Those bosses
paid ₱180-300 each on most nights, so the average couple ended the month poorer: at ₱22000 it bought SN Save No
in 1 of 5 seeds (4 of 5 before). The price is now ₱20000: the efficient couple still cannot buy it before day 22
(the opening day holds it), and the average couple is back to 3 of 5. Seeds 11 and 23 bought PureG on day 16 and
end a few thousand short; the chapter rewards the simulation leaves out (₱4150 by night 23) close most of that. The efficient couple saves about 2.2 times faster than the average one, so a price
alone cannot put both near the finale: a price that times the average couple for day 24 gives the efficient one
the top store a week early. SN Save No therefore opens on **day 22**, the week before Christmas Eve, and costs
what an average couple can save by the finale.

**WalkerMart** stays "coming soon": there is no building or content behind it, and the month ends at the
finale. It is the teaser for what comes after, and is never bought.

### A day, in money (efficient couple, seed 7)

| Day | Tier | Day's sales net | Night bounty | Restock | Money at dawn |
|---|---|---|---|---|---|
| 1 | Sari-sari | 601 | 278 | 520 | 762 |
| 5 | Dale | 5113 | 2395 | 5744 | 3008 |
| 10 | Osev / PureG | 6811 | 5040 | 5312 | 7203 |
| 15 | PureG | about 6700 | 5429 | about 4600 | saving |
| 24 | SN Save No | about 6000 | 5565 | about 3600 | |

From the middle of the month the night pays about as much as the day: defend well and the bounty comes in.

## Day by day

- **Days 1-3.** Learn the change. Each wrong change costs reputation, and reputation gates every tier. Restock
  what sold (the closing screen's Restock tab suggests it). Shutter the window when the front customer is an
  aswang (it gives up after 4 s); never serve one.
- **Days 4-7.** Dale as soon as reputation is 55 and you have ₱1500 plus tomorrow's stock. From Dale each of
  you has a window: two lines, double the customers served. Hire nobody yet.
- **Days 8-14.** Osev (₱5000), then save for PureG (₱10000). The act 2 gate wants Osev by night 15. Pets
  arrive from day 2: pat them every day (bond); Sisiw's bond adds 5% to every bounty per level.
- **Days 15-21.** PureG by about day 14 (the act 3 gate wants it by night 23), then put money into the
  defense for the Aswang (night 15) and into saving: SN Save No costs ₱20000 and opens on day 22.
- **Days 22-24.** Buy SN Save No the morning it opens if you have it; otherwise every peso of the last days.
  The finale (night 24) is a siege with the final boss: spend everything left on towers the evening before.

## Losing a night (bayanihan)

A wrecked store is rebuilt by morning, and it still costs: 8 reputation and the bounty the rest of the night
would have paid. The dawn's repair bills (the store and the neighbors' houses) never take more than half the
wallet; the barangay covers the rest and the dawn screen says how much (`StoreRules.BILL_SHARE`). Before this
a lost night's bill could take everything, and with no money for stock or towers the next night was lost too.

## Boss nights

Only the acts' boss nights bring a boss while the December calendar runs: the Kapre Lord on night 6, the
Aswang Matriarch on night 15, the Tikbalang King on night 23, all three in the siege on night 24 (and on any
advent night that repeats a boss night). Until 2026-12-02 the old waves also brought the Kapre Lord on night 2,
two bosses on night 3 and one or two every night after. After the finale the endless nights rotate bosses again.

## Night pressure (tools/td_pressure.py)

`python tools/td_pressure.py --checker PATH/td_curve_check.py` builds the 24 nights with the real WaveDirector
and runs the tower-defense curve checker from the gamedev-skills repo on them (pressure = DPS the night needs /
DPS the couple's defense money buys; above 1.0 is a wall). Average couple, seed 7, 30 DPS from the players' guns:

| | Nights 1-2 | Nights 3-8 | Night 6 (Kapre Lord) | Nights 9-24 |
|---|---|---|---|---|
| Before the boss fix | 0.83, 4.86 | walls (1.01-5.66) | 2.32 | 0.36-0.73 |
| After | 0.83, 0.98 | 0.34-0.60 | 0.60 | 0.32-0.47 |

Read the shape, not the numbers: the checker buys unlimited Turrets, but the town has a fixed set of pads and
late money goes into upgrades and evolutions, so the late "trivial" readings are not a real finding. Night 2
(0.98) is the tightest: it is the first night with duwende, flyers and brutes together.

## Branches (forest lots)

| | Cost | Pays each morning | Pays for itself in |
|---|---|---|---|
| First lot (level 1) | ₱700 | ₱90 | 8 days |
| Level 2 | ₱450 | +₱70 (₱160) | 6.4 days |
| Level 3 | ₱800 | +₱100 (₱260) | 8 days |
| Second lot | ₱1200 | ₱90 | 13 days |
| Third lot | ₱1700 | ₱90 | 19 days |

Buy the first lot by day 10 and take it to level 2 soon after. Buy a second lot only before day 11, and never
a third: it cannot pay for itself before the finale. A lot bought after day 16 is a gift, not an investment.

## Towers, night by night

The nights grow with the month:

| Night | Waves | Fight |
|---|---|---|
| 1 to 5 | 4 | 2:30 |
| 6, the Kapre Lord | 5 | 2:45 |
| 7 to 14 | 6 | 3:00 |
| 15, the Aswang Matriarch, to 19 | 7 | 3:15 |
| 20 to 22 | 8 | 3:30 |
| 23, the Tikbalang King | 9 | 3:45 |
| 24, Sitan: the only ten | 10 | 4:00, and no sunrise |
| The endless nights after | 8 | 3:30 |

A short night has fewer creatures that pay more, so it is worth the same pesos; its boss is never softer. The
roster grows through the night in this order: walkers (wave 1), duwende (swarms, from night 2), runners, **flyers
about the middle**, brutes, santelmo (night 3 on), sigbin near the end (armored, night 4 on).

| Threat | Best answer | Why |
|---|---|---|
| Walkers, runners | Turret | fast fire, cheap (₱120) |
| Duwende swarms | Albularyo (splash), Lechon Pit (burn) | many small ones at once |
| Flyers | Turret, Albularyo, Air Base | the Cannon, Tanod Outpost, Bakod and Parol cannot hit them |
| Brutes, sigbin | Lantaka Cannon, Rifle | heavy single hits; the Rifle pierces 2 |
| Everything near the store | Asin Shrine (slows), Kampanaryo (stun) | buys the guns time |

- **Night 6, the Kapre Lord** (₱240 bounty): two Cannons upgraded once on his lane, a Bakod to hold him in
  their range, the Rifle on him while the towers clear the rest.
- **Night 15, the Aswang** (₱180): Kampanaryo stuns and knocks back, Lechon Pit keeps burning; Parol Beacon
  makes the towers in its glow hit harder; keep the flyers' answer near the store.
- **Nights 23-24, the finale**: everything you have, upgraded; the Railgun blueprint (₱6000) if a branch or
  the forest gave you spare money; the final boss is worth ₱2000.

## Guns, skills, vehicles, pets

1. **SMG** (₱350) on day 2-3: 11 shots a second, the best gun for the early swarms.
2. **Barong vest** (₱300) before night 6; Anting-anting (₱650) before night 15.
3. **Rifle** (₱600) by night 6 for brutes and the Kapre Lord; one upgrade (₱300).
4. **Skills**: Dash and Heal pulse are yours from the start; Dash level 2 (₱200) to get out of a crowd, Heal
   level 2 (₱300) for the partner who fights. Tsinelas (₱250) early; Kidlat (₱800) once PureG is bought.
5. **Automatic Rifle** (₱1400) after PureG, before night 15.
6. **Vehicles** open after the first memory: the Bike (₱800) only if you go to the forest often; the others need
   blueprints and materials. They are for the forest, not for money.
7. **Pets** cost nothing: pat every pet every day. Sisiw (bounty), Muning (tips), Queenchie (patience).

## Who does what (two players)

- **Day.** From Dale each of you has a window. Before that: one serves and counts change at the main window,
  the other restocks shelves from the bodega and watches the line for an aswang (G pulls your own shutter).
- **Closing.** One restocks (the Restock tab), the other looks at towers and gear. Agree on the big buy before
  pressing it: the tier upgrade takes what you saw, so a double press buys one tier, never two.
- **Night.** One builds and upgrades towers in the build phase, the other buys gear; then both fight, one at the
  store's door and one on the lane the boss takes. A downed partner is revived by the other (or gets up alone if
  both are down).
- **Forest.** Together: picnics and wishes give more when you are both there.
