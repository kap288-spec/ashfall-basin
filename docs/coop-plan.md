# Co-op plan

Dec 22, 2026. Co-op for 1 to 4 players: the whole story, every day, played
together. The game sets itself up for the number of players in the game.
Nothing below is built yet; the stages at the end are the build order.

## Who the players are

- **Solo (1 player):** the game exactly as it is now.
- **2 to 4 players:** the host plays Cal. Everyone else is Ruth's field
  crew for the summer, technicians she sent up to help. The story still
  talks to Cal, and everyone sees and hears it: radio calls, Cal's
  thoughts, the title cards and the ending. Ruth's first call and the
  opening cards say there is a crew when there is one.
- **Conversations:** the player who starts one (walks up to June, picks up
  the radio) makes the choices; the others see the choices and who is
  choosing.

## What changes with the number of players

| | 1 player | 2 players | 3 players | 4 players |
| --- | --- | --- | --- | --- |
| Beds in the research cabin | 1 bunk bed (2 bunks) | 1 bunk bed | 2 bunk beds | 2 bunk beds |
| Quads, 2 seats each (driver and rider) | 1 | 1 | 2 | 2 |
| Each player's own kit: camera, bear spray, receiver, flashlight, binoculars | 1 | 2 | 3 | 4 |
| One of each, shared: logbook, notebook, food locker, stove, radio, doors | 1 | 1 | 1 | 1 |
| Who has to be in a bunk to end the day | Cal | both | all 3 | all 4 |

- **Sleeping:** the evening call plays for everyone first; then each
  player gets into a bunk, the screen shows "Asleep 2 of 3", and the night
  only starts once everyone is asleep. A player who gets up wakes the
  count back down.
- **Tasks:** one shared task list. Any player can do any step. Tasks that
  don't depend on each other run side by side, so players can split up:
  one takes the bearings while another photographs the tracks. A step
  done early by someone else counts when its turn comes (the step memory
  from the day 4 fix), so a player can photograph the bread bag while
  another is still on the pile.
- **The notebook** is shared: every clue, photo and journal note found by
  anyone shows in everyone's notebook. Each player opens it on their own
  screen.

## Animals and danger

- The host runs the animals. Each one reacts to the nearest player, and
  every threat still gives at least two signs before it reaches anyone.
- Spray from any player counts.
- A group standing together is harder to push: a bear is less likely to
  press a charge on three or four people (that's true of real bears).
  Every encounter still happens.
- **Caught:** in co-op a caught player is down, not dead. A teammate holds
  E beside them for first aid within 60 seconds. If nobody gets there in
  time, or everyone is down, all players go back to the last checkpoint
  together. Solo is unchanged.
- Story moments that move Cal (into the mine, the blizzard, a cut to
  dusk) move every player with them.

## How it works underneath

- **Godot's built-in multiplayer** over ENet: host and join by address on
  the same network (LAN) or over the internet by IP (the host forwards a
  port). Steam invites can come later through the GodotSteam addon (MIT
  licence); that is an addon we would add, and I'll ask before adding it.
- **The host runs the story and the world:** `GameState`, `TaskManager`,
  `Notebook`, `TimeOfDay`, the director, spawns, world events, weather and
  the animals' state machines. The other players' games show what the
  host sends them.
- **Each machine runs its own player:** movement, camera, hands, HUD and
  screens stay local and feel instant; their position and actions go to
  the host. Other players appear as walking, riding and sleeping figures
  with their names over them, on the world and on the minimap and map.
- **Interactables:** the first player to press E uses it, and the result
  (a door opening, the stove lit, a sample taken) shows for everyone.
- **Saves:** the host's game saves to its own co-op save, separate from the
  solo save. Anyone can join a game in progress, and appears at the cabin.
  If someone leaves, the game goes on; if the host leaves, it saves and
  everyone returns to the menu.

## Build order

Each stage is committed and pushed with test steps. All of them can be
tested on one Mac by running two to four game windows.

1. **Lobby and players together:** Co-op on the main menu (Host, Join
   by address), a lobby with up to 4 names, everyone in the basin on the
   same day, time and weather, seeing each other move.
2. **Shared story:** dialogue, cards, music, tasks, notebook and
   interactables shared; any player can complete any step.
3. **Sized for the group:** the second bunk bed, the second quad, two seats
   on each quad, everyone's own kit, and sleeping together to end the
   day.
4. **Animals and danger for a group:** nearest-player targeting, the group
   effect, being down and revived, checkpoints for everyone.
5. **Every day checked for 2, 3 and 4 players:** a test harness runs
   several game copies and plays each day's steps, including each
   encounter. Then hand-testing notes per day.
