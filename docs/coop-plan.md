# Co-op plan

Dec 22, 2026. Co-op for 1 to 4 players: the whole story, every day, played
together. The game sets itself up for the number of players in the game.
The stages at the end are the build order; "Built so far" says what is
done.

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
| Bedrolls on June's and Rook's floors (days 8 and 12) | 0 | 1 | 2 | 3 |

- **Sleeping:** once the day's tasks are done, each player lies down in a
  bunk (or a bedroll); the view dims and says who they're waiting for, and
  the others get a note ("Sam lay down (1 of 3)"). When everyone is lying
  down, the story moves on for all of them: the evening call and the
  night, or on nights 2 and 6 the wake-up at 2 a.m. E gets up again, and
  out of the count.
- **Kit:** everyone has their own camera, spray, receiver and lamp. The
  food bag is one bag: whoever picks it up carries it (if they leave, Cal
  has it).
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

- **Godot's built-in multiplayer** over ENet: host, and join with a join
  code (the host's address and port in 8 letters) on the same network,
  over Tailscale, or over the internet once the host's router lets friends
  in (UPnP, from the lobby). Codes that work anywhere with no router help
  would need a relay server in between (Steam's, or one we run). Steam
  invites can come later through the GodotSteam addon (MIT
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
  solo save. Anyone can join a game in progress, and appears beside Cal.
  If someone leaves, the game goes on; if the host leaves, it saves and
  everyone returns to the menu.

## Build order

Each stage is committed and pushed with test steps. All of them can be
tested on one Mac by running two to four game windows.

Status: stages 1 to 3 are built (see "Built so far" below); 4 and 5 are next.

1. **Lobby and players together:** Co-op on the main menu (Host, Join
   with a code), a lobby with up to 4 names, everyone in the basin on the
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

## Built so far (stages 1 to 3)

- `Coop` (autoload) hosts and joins over ENet on port 24680 (`-- --port=N`
  for another), keeps the roster (the
  host is slot 0, the crew 1 to 3 in join order, gaps filled first), and
  carries every message. A crew member's story calls go to the host
  through `Coop.forward` (only the calls in `FORWARDABLE`); pure state
  changes also happen at once on their own game, which the host's next
  state update confirms.
- `CoopLobby` on the main menu: name, Host, Join with a code, the roster,
  and for the host their join codes and a start choice (a new game, or
  continue the co-op save) and Start. There is no starting on a later day
  from the menus; `--day=N` on the host's command line does it, for testing.
- Join codes (`JoinCode`, `scripts/coop/`): 8 letters holding an IPv4
  address, the port (24680 to 24695) and 4 check bits, shuffled so
  neighbouring addresses don't look alike. The join box also takes an
  address or `address:port`. `Coop.join_codes()` gives the host's: the
  Wi-Fi ones (best first), Tailscale's (100.64.0.0/10) and, once
  `RouterPort` has had the home router forward the port by UPnP (on its
  own thread, closed again when the session ends), the internet one. The
  host's pause menu shows them too, for late joiners.
- `CoopSession` in the game scene: poses 15 times a second, the clock once
  a second, the story state whenever it changes (a crew member's game
  shows the toasts for what someone else found), the world (what was
  used, the cabin's door, windows and lights, the drill camp trailer's
  door), the director's world effects, conversations line by line, and
  every animal ten times a second with their calls. A door reads as where
  it is swinging to, so no game mistakes one caught mid-swing for the old
  state; the screen door swings open for whoever comes up to it, the other
  players' figures included.
- Photos: each player's are named apart (`s<slot>_` in the file name) and
  saved as JPG; the file goes to every other game ("photo_file", kept at
  the same `user://photos/` path, only there) and the notebook entry to the
  host's (`Notebook.add_photo` is forwarded), so the shared notebook shows
  every photo on every screen. A late joiner is sent the photos so far.
- Conversations: whoever's action started one makes its choices; the
  others see the choices dimmed with who is choosing.
- Spawns are laid out alike on every game (the day seeds the random
  numbers) and a late joiner gets where everything stands.
- Animals run on the host; on the crew's games they are puppets that
  follow it. They go for the nearest player who isn't down, and a crew
  member's spray and noises reach the host's animals.
- Being caught takes everyone back to the last checkpoint together.
- Crew avatars (`CrewAvatar`) in four looks, with name tags, on the
  minimap and the field map in each player's colour.
- In co-op the pause menu doesn't pause the game for the others.

Stage 3, sized for the group:

- `Game.party_size` is how many the world is set up for: the host's game
  sets it to the roster's size each morning and grows it at once when
  someone joins (it shrinks only the next morning); crew games take it
  from the world message. `Game.bunks_for` and `quads_for`: one of each
  for one or two players, two for three or four.
- `WorldBuilder.set_party` puts out the second bunk (`BuildingsCabins.bunk_bed`,
  at the research cabin's `Anchor_bunk2`, along the north wall; the drip
  bucket moved out of its way) and a bedroll (`PropsItems.bedroll`) per
  guest on June's and Rook's floors (`Anchor_floor1` to `3`).
  `WorldBuilder.berths(target)` lists where people lie for each bed target
  and where they stand up.
- Sleeping: every bed's `Interactable.intercept` is `Game._try_sleep`. In
  co-op, when the bed would move the story on (`TaskManager.would_count`),
  the player lies down in the first free berth (`lie_down`: the view rides
  a marker over the pillow, E only gets up) and tells the host ("sleep").
  The host keeps `sleepers` and sends them ("sleepers"); once everyone
  lies on the same bed target it tells the story, and if the day isn't
  over (the 2 a.m. nights) sends "wake". Solo the bed is as before.
- Quads: `QuadKeeper.quads` (one or two, `set_count`; the second is
  delivered beside the first and saved under "others"), each with a
  driver's seat and one behind on the crate (`Quad.back_seat`). E takes
  the driver's seat if it's free, else the one behind. The host's game
  hands out seats (`claim`; crew games ask with "quad_claim" and wait for
  "quad_seats", or "quad_refused"). The driver's game runs the quad's
  physics and sends "quad" 20 times a second; every other game shows it
  `remote`, following that (`Quad.follow`). Getting off sends where it was
  left ("quad_park"); a parked quad's headlight switch goes to everyone
  ("quad_lights"). A rider behind hops off only when it's slow, and goes on
  foot near trouble like the driver.
- `CrewAvatar.on_seat`: a rider's figure sits exactly on their seat in
  each game's quad, feet on the footrests; a sleeper's lies in their berth.
- `GameState.SINGLE_ITEMS` (the food bag) are carried by one player
  (`holders`, saved); `GameState.carries` is what `Hands` shows.

### Testing co-op on one computer

```sh
godot --path ~/ashfall-basin -- --host --players=2          # starts when 2 are in
godot --path ~/ashfall-basin -- --join --name=Sam            # in a second terminal
```

`--join=CODE` joins with a join code (the coop check's crew join with the
code for 127.0.0.1:24690, `XHQK-0NAZ`).

`--day=N` on the host starts on that day; `--players=3` or `4` waits for
that many; `--port=N` on all of them uses another port.

`scripts/tools/coop_check.sh 4` runs a host and three crew games headless
(port 24690) acting out the start of day 1 together, and prints PASS or
FAIL for each. `scripts/tools/coop_party_check.sh` runs three on day 3:
two quads and two bunks, riding (one behind), parking (every game must
agree where), and all three sleeping into day 4. The unit tests are in
`tests/unit/test_coop.gd` and `test_coop_party.gd`.

