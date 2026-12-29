# Audit of the rules, version 0.4 (29 Dec 2026)

Measured by `tests/audit.tscn` and by the bot, not by people. Run again after any change to fighting:
`godot --headless --fixed-fps 60 res://tests/audit.tscn` (add `-- bush wall` for single parts).

| What | Measured | Wanted |
|---|---|---|
| Six soldiers 13 m off, hero crouched in a bush, shooting | 6 of 6 dead in 9-11 s, no damage, 4 runs of 4 | a shot gives the bush away |
| Hits on the hero from men outside a 20:9 screen (outpost, 16 runs) | 54 of 95 | under 10 % |
| Shots over sandbags at 14 m | crouched 0 of 12, standing 12 of 12 | crouched: rise, shoot, drop |
| Loading after the radio is blown | 11 soldiers alive again, 3 within 20 m; dead in 10 s if idle | the dead stay dead |
| Loading in the escape | 0 hunters (first time 4) | 4 |
| Rifle, shot at once: 8 / 15 / 25 m | 20 / 18 / 10 of 24 | keep |
| Rifle, waited for gold | 24 of 24 at all three | keep |
| Machine gun, at once: 8 / 15 / 25 m | 20 / 16 / 6 of 24 (first round) | needs a job of its own |
| Seconds alive in the open, 1 / 2 / 4 / 8 men, standing | 11 / 7 / 6 / 5 | keep |
| Four men, sprinting / sprinting and rolling | 13 s / 9 s | a roll should help |
| Seen when a soldier looks at you: standing 6 / 26 m, crouched 15 / 20 m | 0.4 s / 1.8 s, 1.8 s / never | keep |
| A guard whose friend died beside him | calm again after 41 s | stays on edge |
| Ambush with a hero who does nothing | comrades kill 3-4 of 6 in 90 s | keep |
| Whole chapter with the talking | 6 min 20 to 7 min: 74 s talk, about 1 min empty walking | |

From reading the code: a grenade lands on the locked man or 11 m ahead, with no way to aim it; comrades take no orders and cannot die;
soldiers differ only by gun, the sergeant by health; nothing is earned or kept between tries; no difficulty setting.

## After the changes, version 0.7

| What | Before | Now |
|---|---|---|
| Hits from men outside the screen | 54 of 95 | 0 of 420 |
| Six soldiers against a man in a bush | he always won unhurt | as dangerous as standing in the open |
| Crouched behind sandbags, shots that get over | 0 of 12 | 12 of 12 |
| Loading after killing 6 of the outpost's 14 | all alive | 8 there |
| Loading in the escape | 0 hunters | 4 |
| Rolling again and again against four men | shorter life than sprinting | about the same; bullets pass during the roll |
| Machine gunner: from the front / from the side with the knife | | 0 of 6 / 8 of 8 |
| Dog 4 m from a man hidden in a bush | | finds him in 2 s |
| Bot storms the outpost: Story / Fighter / Legend | | wins 6 / 1 / 0 of 6 |
