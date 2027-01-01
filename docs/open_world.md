# The open world (working name "Free Land")

Decided with Samir on 30 Dec 2026. A second mode beside the campaign.

- Goal: start with nothing, find gear, build a hidden camp, free the land from the army village by village.
- Enemies: the army (it takes the place of zombies) **and** other players. Players can team up, **4 at most**.
- A team that frees a village hangs its flag there. The village then gives food and medicine, a place to come back to, and warnings.
- Villages can be taken **at any hour**, also while their owners are offline.
- Whoever kills a player takes **everything he carried**.
- Survival is **medium**: hunger, thirst, bleeding, cold nights. No sickness, no broken bones.
- Travel: on foot, mules and horses (quiet, carry loot), cars and army trucks (loud, need fuel), motorbikes.
- A hidden camp can be found and **robbed**.
- Ready phrases ("don't shoot", "ally"...) and a microphone.

Suggested by Claude, not decided by him: seasons that end when the airbase falls; 20 to 30 players a server; friendly fire on;
a poor and quiet corner for new players; loners live from smuggling.

## Order of work

1. DONE in 0.13. Open world offline, 1 x 1 km: loot, backpack, survival, camp, one town, villages, the airbase, strangers played by the computer who understand the phrases.
   Before going online he chose to make it rich for one player first (30 Dec 2026):
   - DONE in 0.14: convoys to ambush, two smugglers who swap things and sell news, a hidden pocket.
   - DONE in 0.15: a camp that grows (bigger chest, workbench, stable, guards who eat, a net); bodies can be hidden, the search has a circle one can slip out of, soldiers give up and talk.
   - DONE in 0.16: a goal (the airbase grows weaker with every free village, the army hits back, a last battle, a new season, small jobs for villagers); villages that take guns, a mast, fuel and planes to blow up,
     an army that learns from how he fights, a name that makes careful strangers join, rain and mist.
   - DONE in 0.18: a map that begins almost empty and fills in where he goes, with sightings that fade, his own marker and pencil route, orders to friends from the map, officers' maps, danger by day and night,
     and, if he wants it, a land that goes on while he reads.
   - DONE in 0.19: things are inside cupboards, drawers, lockers, suitcases and crates; looking takes time and makes noise; each place has its own things; less food; new models and pictures.
   - DONE in 0.20: locked boxes (key, crowbar, charge), wells, boats, ruins, haystacks and wrecks to look through, buried boxes that letters tell of, boots, knife, padded coat, gun parts, gold and cigarettes, a map that remembers searched houses.
   - DONE in 0.21: a stolen uniform that works from a few steps away, grenades on a wire and charges under a road, binoculars that mark men, a rifle with a scope and a silent pistol.
   - DONE in 0.22: a new shape of the land (cliffs, ridges, narrow valleys, stepped fields), five regions with their own ground, plants, air and names, better ground, a paper map with hill names, heights and footpaths.
   - DONE in 0.23: places worth finding: the old fort with prisoners who join him, a quarry with explosives, a watermill whose miller tells news, a waterfall with something behind it, a cave that becomes a second home,
     a lighthouse to look out from; ten shepherds' huts, two fords, five villages that no longer look alike.
   - DONE in 0.24: his men: volunteers in free villages, medic, scout and gunner, up to five of them, "attack together", "cover me", "hold fire".
   - DONE in 0.25: three officers with a name and a habit (hunter in Tizi, marksman at the airfield, heavy man in Bahra); who escapes comes back stronger; beside the roads: wounded men, false ones, broken-down trucks.
   - DONE in 0.26: hares, partridges and boars to hunt; fishing at the piers and at five places of the river; roast meat, grilled fish and soup at his own fire, each with a help of its own. Boar is not eaten: it is bait for dogs.
2. Two to four phones together, with the microphone.
3. A server for 20 players, saved characters.
4. The map grows to 2 x 2 km with the city.

Written with step 2 in mind: everything a stranger does goes through the same doors a second player will use
(`Stranger` is a `Person`; phrases go through `Land.say_phrase(who, key)`; loot through `Bag`).
