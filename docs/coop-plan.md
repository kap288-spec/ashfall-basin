# Co-op plan (not started)

Dec 20, 2026. A plan for a two-player co-op mode, written for when we get
to it. Nothing here is built yet.

## The design question first

The design doc's game is about being alone: "a lonely, beautiful
landscape, a voice on the radio", and Cal is "the only other person in the
valley" besides those hiding there. A second player changes that, so the
story has to make room for them. Three ways:

1. **A second technician.** A new character (say, Cal's field partner for
   the summer) is written into the story. Dialogue lines for "Cal" become
   lines for whichever player speaks, or for both. This is the most work:
   every day file, conversation and ending has to be checked, and some
   scenes (Cal alone in the mine, the blizzard) need a reason the partner
   isn't there or a version with both.
2. **A partner without a story.** The second player is an unnamed
   volunteer who helps carry, track and scare off animals but never
   speaks in conversations; the story still talks to Cal. Least story
   work, but the partner is a ghost in cutscenes and calls.
3. **Co-op as a separate mode.** The story stays single-player. Co-op is
   a free-roam "field season" in the same basin: tasks for two (bearings
   from two spots at once, one watches while one collects samples),
   animals, weather and nights, no mystery.

Option 2 is the quickest to a playable co-op; option 1 is the best game
if co-op is meant to be the main way to play.

## How it would work technically

- **Godot's built-in multiplayer** (`MultiplayerAPI`, `MultiplayerSpawner`,
  `MultiplayerSynchronizer`) over ENet for LAN and direct IP first. Steam
  (invites, NAT punch-through) later through the GodotSteam addon, which
  is an addon we would add, not write.
- **The host runs the world.** The story singletons (`GameState`,
  `TaskManager`, `Notebook`, `ThreatDirector`, `TimeOfDay`, the director,
  `Spawner`, `WorldEvents`, the animals' state machines) run only on the
  host; clients get their results. Each player's own body, camera, hands
  and UI run on their own machine and send their position and actions to
  the host.
- **Animals hunt the nearest player.** Encounters, warning signs and
  checkpoints need to handle two people: who a bear charges, what
  happens when one player is caught (revive within a time limit, or both
  go back to the checkpoint).
- **Shared things:** time of day, weather, tasks, the notebook (one
  shared notebook, or one each with shared clues), dialogue shown on
  both screens, interactables (the first to press E uses it; the food
  locker, the door, the stove all change for both).
- **Saves** are the host's. A client joining takes the host's state.

## What would change in the code

- `Player`, `Hands`, `Interactor`, the HUD and the minimap: one per
  player, owned by that player.
- The director (`game.gd`): spawn a player per peer, send effects and
  cards to everyone, checkpoints for two.
- Every system that reads "the player" (TaskManager `reach`,
  `Presence`, `RiverCurrent`, animals, the minimap's markers) has to look
  at each player, or the nearest.
- Network sync for animals (position, state, animation pose), the
  spawned props' used state, doors, lights and the weather.
- A lobby screen: host, join by address, and later Steam invites.

## Rough order and size

Sizes are relative to each other: about the work of the minimap (small),
the mid-day save (small), or the river with its current (medium).

1. Two players walking the basin together, seeing each other, same time
   and weather (medium).
2. Interactables, tasks and the notebook shared (medium).
3. Animals and encounters for two, being caught, checkpoints (large;
   the riskiest part).
4. Story changes for the chosen option above (option 2: small; option 1:
   large).
5. Steam lobbies and invites, and testing over the internet (medium,
   and it needs two computers to test properly).

## Decisions needed before starting

- Which of the three options above.
- LAN and direct IP only, or Steam from the start.
- Exactly two players, or up to four.
