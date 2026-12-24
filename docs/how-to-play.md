# How to play (and test) Ashfall Basin

Open the project in Godot 4.8 and press **Play** (F5). The game starts at the
main menu. **New Game** starts day 1 at the trailhead. **Continue** carries on
where you left off. The game saves at the start of every day, every minute or
so while nothing is happening, after each finished step, and when you quit
(Esc > Quit or Main menu, or closing the window). If you quit during a
conversation, Continue goes back to just before it; if you quit while an
animal is after you, it goes back to just before the encounter.

## Controls

| Key | What it does |
| --- | --- |
| W A S D, mouse | Walk and look |
| Shift | Run (uses stamina) |
| Space | Jump; skips a dialogue line |
| E | Use, talk, pick up (the prompt says what); also skips a line |
| 1 to 9, mouse wheel, Q / R | Pick the item in hand |
| Left mouse | Use the item in hand (take a bearing, take a photo, spray, sound the horn, open the map...) |
| Right mouse | Raise the camera to zoom; with the telemetry receiver, change the collar channel |
| Tab or N | Notebook: tasks, the pack (the six collared wolves and what has happened to each), clues, questions, journal, photos |
| M | Map: your position, what is left to do, bearings you took, your marks (click to mark, right-click to remove) |
| F | Headlamp |
| G | Shout ("Hey bear!"); scares off bears and cats you are facing |
| H | Howl: Cal cups their hands and howls up at the sky (a few seconds, standing still); the wolves may answer |
| 1 to 4 | Choose a dialogue answer when choices are up |
| Esc | Pause and settings |

## The research cabin

The plank door opens and shuts with E. You can't sleep with it standing
open: shut it before you get into the bunk. The screen door outside it is on
a spring: it swings open as you walk up and slaps shut behind you. After the
black bear's visit on night 2 it lies in the grass by the porch.

## Reading the logbook

Press E on the logbook on the cabin desk to read it (on day 1 Cal reads it
aloud; after that you can read it any time). It opens on the last page
written.

| Key | What it does |
| --- | --- |
| D, Right arrow, mouse forward button, wheel down | Next pages |
| A, Left arrow, mouse back button, wheel up | Previous pages |
| Click a bottom page corner | Turn that way |
| E or Esc | Close the book |

## Riding the quad

From day 3 the project's quad is parked by the cabin. Look at it and press E
to get on. It stays where you leave it. The map and the minimap show where
it is parked; when it's off the minimap's edge, a quad tag on the rim points
the way with how far it is.

| Key | What it does |
| --- | --- |
| W | Gas |
| S | Brake; once stopped, reverse |
| A / D | Steer |
| Mouse | Look around (to either side, not behind you) |
| E | Get off (it brakes to a stop first); looking down at the light switch, flip the headlights |
| L | Headlights on / off |
| 1-9, scroll, left / right click | Your kit works from the seat: photos, bearings, the spray, the horn, the map (no howling, and the food bag stays stowed) |
| F / G | Headlamp / shout |

The headlights have a toggle switch on the instrument pod between the
handlebars; look down to see it, with a green lamp beside it that's lit
while the headlights are on. L flips it while you ride, or look down at it
and press E (the passenger can't reach it). On foot, look at the
switch from beside the handlebars and press E (look at the quad anywhere
else and E still gets on). The lights only shine while the engine runs: if
you leave the switch on, they come on the next time you ride. The switch
stays where you left it, in saves too.

It does about 60 km/h on a trail, slower uphill and off the trail. It won't
climb slopes steeper than about 32°, it stops against trees, rocks, logs and
walls, and it can't drive into water deeper than about 0.6 m, so cross the
river on the footbridges. Animals hear it coming. When an animal gets
stressed, or you come near an animal encounter, Cal switches the engine off
and goes on foot until it's over.

## The minimap

The minimap in the bottom-left corner is a close-up of the field map, about
200 m across with north up: you are the arrow, trails are the red dashes. A
filled gold marker is the objective shown at the top left, an open ring is
another task's, and a tick is a telemetry spot you have already used.
Markers past the edge sit on the rim pointing the way, with the distance.
It shows "No map underground" in the mine and can be turned off in the
pause menu (Minimap).

## Items

- **Telemetry receiver.** Hold it and turn slowly. The beeps get louder when the antenna points at the collar. A mortality collar beeps twice as fast. Click to take a bearing. Bearings from spots at least 40 m apart cross on the map where the collar is.
- **Camera.** Right mouse raises it, left mouse takes the photo. The photo counts if the subject is in frame, in range and not hidden.
- **Bear spray.** You get ten bursts a day. Spray when a charging bear is within about 8 m.
- **Air horn.** Loud. It drives off black bears and stops most animals.
- **First aid kit.** When someone needs treatment, the kit is put in your hand. Click to start.
- **Trail cameras** (day 3). The hotbar shows how many you have left (×3). Each spot in the gorge has a stake with orange flagging tape: look at it and press E to strap a camera up. Cal's hands do it if they can step up to the stake. A camera stays where you put it for the rest of the game.

## Co-op (2 to 4 players)

Main menu → **Co-op**. One player chooses **Host a game** and is Cal. The
lobby shows them a **join code** like `K7F2-9QXA` (with a Copy button);
the others type it under **Join a game**, choose **Join**, and play Ruth's
field crew. The host chooses a new game or (once there is one) their
co-op save, and presses **Start**. Anyone can join a game in progress: the
host's pause menu (Esc) shows the code too.

Which code to give:

- **Join code**: for friends on the same Wi-Fi. If the lobby lists more
  than one, try the next if the first doesn't connect.
- **Internet code**: for friends anywhere. The host presses **Get a code
  for friends outside your Wi-Fi** and the game asks their home router to
  let friends in (UPnP), until the host leaves. If the router says no, it
  says why: turn on UPnP in the router's settings, or use Tailscale.
- **Tailscale code**: shown when the host has Tailscale (free, tailscale.com)
  running. Both players install it and the host shares their computer with
  the friend from Tailscale's admin page; then the code works from anywhere,
  with no router settings.

A code stands for the host's address, so it can change when they move to
another network; it's always the one in their lobby. The joiner can also
type the host's address instead (`192.168.1.20`, or `address:port`). Both
players need the same build of the game.

- The story is shared: any player can finish any step, and clues, notes,
  photos and the logbook are the same for everyone.
- Whoever starts a conversation makes its choices; the others see them.
- The others show on the minimap and the field map in their colours.
- Esc doesn't pause the game for the others. Main Menu from the pause
  menu leaves the game; when the host leaves, everyone goes back to the
  menu and the host's game is saved (its own co-op save, apart from the
  solo one).
- Animals go for whoever is nearest. If one catches anyone, everyone goes
  back to the last checkpoint together.
- The world fits the group: one quad and one bunk bed for two players,
  two of each for three or four, and bedrolls on the floor when you stay
  at June's or Rook's.
- Each quad has two seats. E on a free quad takes the driver's seat; if
  someone is driving, E rides behind them. Riding behind, E hops off once
  it's slowed down.
- To end the day everyone has to go to bed: E on a bunk lies you down and
  the view dims until the others do too (it says who you're waiting for).
  E gets you up again. The same goes for the nights you're woken at 2 a.m.
- Everyone has their own camera, spray and lamp, but there's one food bag:
  whoever picks it up carries it.

To try it on one computer, run two copies from two terminals:
`godot --path ~/ashfall-basin -- --host --players=2` and
`godot --path ~/ashfall-basin -- --join --name=Sam` (`--join=CODE` joins
with a code; a bare `--join` joins this computer). Add `--day=N` to the
host's to start on a later day. F7 (skip a day) works only on the host's game.

## Testing shortcuts (debug builds, i.e. playing from the editor)

| Key | What it does |
| --- | --- |
| F6 | Completes the current step of the first unfinished task. For a "reach" step it moves you to that place. |
| F7 | Skips to the next day |
| F3 | Debug overlay (frame time, position) |
| [ / ] | Moves the clock back / forward |

There's no picking a later day in the menus (the game is played from day 1).
For testing, start on a later day from the command line (from any folder):
`godot --path ~/ashfall-basin -- --day=8`. `--path` must point at the game folder; `--path .` works only when the terminal is already in it. `--day=8` without the `--` works too.

The earlier days' guaranteed rewards (clues, flags) are filled in, and what Cal put up on them (the day 3 trail cameras) is in place. Starting this way replaces your save.
