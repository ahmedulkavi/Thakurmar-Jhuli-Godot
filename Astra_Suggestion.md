November 30, 2026

# The Prince’s Forest — game review

The game is strongest when a discovery changes how the player reads a familiar place. Three blue bats turn a branch staircase into a route to the canopy. The Naga Ring turns a fatal river beneath the ruins into an entrance to another kingdom. I would build around those moments and give the existing rewards and ending a more reliable payoff before adding another area.

## Strengths worth preserving

- **Shakchunni gives the game a distinct identity.** Her conch-shell bangles frame the hand the player needs to watch. The reaching arm threatens a marked position, the floating islands bring the prince within striking distance, and her laugh signals a change in tempo. Her folklore, silhouette, and attack pattern all help the player remember the same encounter.
- **Combat rewards reading an opponent.** A shade commits to its lunge, giving the player a chance to interrupt or jump clear. Royal’s buffered slash and thrust reward timing, Steel turns an incoming hit into a counter opportunity, and Hunter trades magic for distance. The Other Prince reuses that vocabulary against the player when his frontal guard reflects an arrow. That makes him a particularly fitting rival.
- **Movement develops across the journey.** Variable jump height and a short grace period at ledges make the opening branches a forgiving place to learn. The underwater kingdom then gives the player free movement and time to explore without a breath timer. At the castle, adjusting grip height changes a rope’s swing arc, and lifts break up the climb. Ringing the summit bell gives the final ascent a physical finish.
- **The fountain makes resources meaningful.** A player can bank a checkpoint, recover, and choose how to spend Essence, while resting brings enemies back. The Healing Amulet is an especially good reward because landing sword hits earns magic, then healing asks the player to find a safe opening. It changes decisions in the next fight.

## Improvements in priority order

1. **Give retry and replay distinct outcomes.** The victory screen’s “Walk Again” button uses the same restart handler as a checkpoint retry. Once a checkpoint is active or a boss has fallen, that handler restores the fountain state. Give defeat a “Retry at fountain” action and victory a “Start new journey” action. Verify both through their on-screen buttons. A retry should retain purchases and the ring. A fresh journey should restore the sword pickup, close the shortcut and castle gate, and revive both bosses.

2. **Deliver the Blood Blade reward before charging for it.** Earning the Blood Amulet takes three guardian fights, a newly revealed ladder, and a running jump. Royal Stance II and Blood Blade then cost 200 Essence each. The skill description promises increased reach at a steady health cost, but the purchase currently sets an unlock flag with no corresponding combat effect. Implement the tradeoff or disable the purchase until it works. A simple acceptance check is to place a shade just beyond normal sword reach, activate Blood Blade, and verify that the strike connects and the health cost is visible.

3. **Teach stance controls at the moment they change.** The control legend calls H “Heal,” although healing requires a purchased amulet and H performs a roll in Hunter. Show the current action and input when a stance is equipped, using the player’s active input device. At the first Hunter unlock, give the player room to try one arrow and one roll before the next threat. Check whether a first-time player can perform both and explain which resource each consumed.

4. **Let the rival’s fate carry through to the bell.** The Other Prince’s Humanity drains during the duel. Winning with less than 33% remaining gives the player a demonic form, yet the summit screen uses the same “The Prince Prevails” line. Foreshadow the connection with a brief shared pulse between the two princes during the duel. At the summit, let the bell’s sound or the closing line acknowledge which prince rang it. This would give an existing combat consequence a story payoff with very little additional exposition.

## Suggested mechanics

1. **Lure a golem into breaking a wall.** I would prototype this first. On a castle landing, place a cracked wall beside a golem and let the player glimpse a lift dock through it. The first slam nearby shakes dust from the cracks. If the player draws the golem closer and jumps clear during its windup, the next slam breaks through and opens a shortcut to the dock. This gives the player a reason to keep a dangerous enemy alive for one more attack. The existing route still works for anyone who defeats it immediately.

2. **Ride underwater currents with the Naga Ring.** In the first submerged chamber, let the ring pulse as a stream of bubbles begins rising from a vent. Swimming into the stream carries the prince up to a balcony. Swimming sideways lets him exit at any height. A later chamber could put a coral sentinel opposite the current, giving the player a choice between riding high for cover and slipping out early to approach the sentinel. Start with one vent and a ledge players can drop from to try it again.

3. **Catch Shakchunni’s bangles on a branch.** Place a forked banyan limb beside one arena platform. During a marked arm strike, the player can stand by the fork and leap away after the target settles. If her wrist passes through the fork, the bangles catch with a clatter and the limb bends, leaving time for a sword strike. Have her tear the limb free afterward so this creates one memorable opening per fight. A player who spots the fork from below then has a reason to climb toward it.

4. **Let the player spend an opening to preserve the rival’s Humanity.** Once during the duel, when the Other Prince is recovering from a committed sweep, let his crown slip to the floor. The player can use those seconds to attack or press the existing interact button beside the crown to return it. Returning it restores a visible segment of Humanity, but the rival gets back to his feet unharmed. His reaction and the immediate change in the meter would show what that decision cost and what it bought before the summit ending pays it off.

## Review basis

I reviewed the current Godot project and ran four headless integration suites. The combat suite passed. The castle suite reached the bell and displayed victory. The skill tree, river ruins, and castle suites each failed a fresh-journey check, covering purchased skills, the ring and shortcut, and the rival and castle gate respectively. These were scripted runs. Pacing, audio balance, and first-time discoverability still need a hands-on playtest.


## New unlockable skills and stance synergies

I would give each stance a different way to move through the world. Royal carries the prince across open space, Hunter lets him choose a pivot in midair, and Steel lets him commit to a landing. Use one rebindable **Technique** button for all three. The existing attack, Hunter roll, and focused heal keep their own inputs, so learning a new skill never costs the player a familiar move.

### Royal — Air Dash

Tap Technique in midair to burst horizontally in the chosen direction. Trigger it just after takeoff to slip beneath an overhang, or save it until the jump’s apex to reach a far ledge. Landing restores one dash. Switching stances preserves whether it has been spent. Give it no damage immunity so the Hunter roll still has a distinct defensive purpose.

**First unlock I’d build.** Show a shrine balcony across a gap near the forest entrance, just beyond the longest running jump. Award Air Dash later on the main path, then let the player dash back across that same gap from the far side and drop a ladder. The reward changes how the player reads the forest and creates a shortcut in the same jump.

### Hunter — Tether Arrow

Tap Technique to fire a line at a brass ring within range. Highlight the selected ring before firing so a controller player can line up the shot. The line catches the prince’s existing momentum and turns it into a swing. Press Jump to release. A low release sends him forward under a ceiling, while a late release sends him upward through a shaft. Give tether shots their own free traversal use so a player who spent their magic in combat can still get home.

**Royal → Hunter.** Put a ring just beyond tether range from a ledge. Jump, dash under the ring, switch to Hunter, then catch it while still moving. The dash supplies the speed for a longer swing. On the first teaching route, put solid ground below the ring so a missed catch takes seconds to retry. Later, hide an optional room above the swing’s apex for players who learn the late release.

### Steel — Plunging Strike

Press Technique in the air to drive straight down. A short drop breaks visibly cracked tiles. A longer fall sends a shockwave along the floor that staggers nearby enemies. Give the prince a brief kneeling recovery on impact. Dropping early is safer, while climbing for a stronger hit gives a moving enemy time to leave the landing zone.

**Hunter → Steel.** Swing over an enemy formation, release near the top, then switch to Steel and plunge between the enemies. The same sequence can open a cracked gallery floor above a hidden chamber. Give cracked floors a recognizable split and let players see into the first chamber from below before they earn the skill. That turns a familiar dead end into a destination worth remembering.

### A combat synergy — steal an opening

A successful Steel counter could leave a bright fracture on the opponent’s guard for the duration of its recoil. Give the player two ways to spend that opening. Switch to Royal and land a thrust to launch a light enemy for an aerial follow-up, or switch to Hunter and shoot the fracture to pin the enemy’s feet long enough to retreat and heal. The first hit consumes the fracture. Heavy bosses could take a brief stagger in place of launch or pin, keeping the choice useful in a duel. Let players queue the stance change during the counter animation so the challenge is choosing a follow-up and landing it.

**Progression.** Put any stance and technique required for the main route on a guaranteed discovery path. The current fountain sells Steel and Hunter for Essence, so a mandatory tether crossing would otherwise turn a movement puzzle into a currency check. Keep combined techniques on optional routes at first. I’d playtest the dash loop before building the other two skills and watch whether players recognize the old balcony and try to reach it without an objective marker.
