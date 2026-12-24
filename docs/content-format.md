# Story content format

All story text lives in JSON under `data/`. The game reads it at run time;
nothing here is compiled in. This file is the contract between the writing
and the code: if a field is not listed here, the game ignores it.

## Files

```
data/characters.json        who speaks, and their subtitle color
data/clues.json             every clue and notebook question
data/endings.json           the three endings and their epilogue cards
data/days/dayNN.json        one per story day (day01.json ... day13.json)
data/dialogue/<id>.json     one per conversation (radio call or face to face)
data/logbook.json           the research cabin's logbook, read on the desk (see "Books")
data/pack.json              the six collared wolves, for the notebook's Pack tab
data/places.md              (reference only) named places in the basin
```

## Conditions and effects

Many objects take an `"if"` condition and an `"effects"` list.

**Condition** (all keys optional; every key given must hold):

```json
{"flag": "june_trusts", "value": true}
{"flags": ["saw_bait_pile", "has_danny_notebook"]}     // all set (truthy)
{"not_flags": ["hollis_dead"]}                          // none set
{"stat": "ruth_trust", "min": 2}                        // also "max"
{"clue": "paws_in_bag"}                                 // clue found
{"clues": ["a", "b"]}                                   // all found
{"any": [ {...}, {...} ]}                               // any sub-condition holds
```

**Effects** (a list, run in order):

```json
{"set": "june_trusts"}                  // flag = true
{"set": "met_hollis", "value": false}   // flag = value (bool, number or string)
{"add": "ruth_trust", "value": 1}       // add to a number stat (may be negative)
{"clue": "paws_in_bag"}                 // add a clue to the notebook
{"item": "bear_spray"}                  // give the player an item
{"item": "trail_cameras", "count": 3}   // give several of an item (the hotbar shows how many)
{"remove_item": "first_aid_kit"}        // use up an item (all of it)
{"event": "helicopter_arrives"}         // fire a named world event (see below)
{"dialogue": "day06_mara_scream"}       // start a conversation now
{"note": "Danny's map shows a den above Elk Wallow."}   // a line in Cal's journal
{"hint": "Hold up the antenna and sweep."}              // on-screen hint, once
{"time": 2.0}                           // jump the clock forward to this hour (a cut; the clock waits there until the step that cuts is done)
{"teleport": "theo_camp"}               // move Cal to a place (after a fade)
{"weather": "storm"}                    // change the weather now
{"music": "tense"}                      // change the music mood now
{"card": "Two hours later"}             // a short title card over black
{"ending": true}                        // the story is over: play the ending
{"photo": {"image": "card1_wolves", "title": "Card 1 of 3", "stamp": "CAM 1  07/12  03:04 AM"}}
                                        // a trail-camera picture on the cabin laptop's screen
{"photo": ""}                           // put the picture away
```

A `photo` stays up over the game, above the subtitles, until the next
`photo` replaces it, `{"photo": ""}` or the conversation ends. `image` is a
picture in `art/textures/ui/trail_cam/` (without `.png`), rendered by
`scripts/tools/render_trail_cam_photos.gd`; `title` sits over it and
`stamp` is the camera's own strip along its foot. Day 5's cards show one
picture per line as Cal talks through them.

### World events

`{"event": ...}` names the game knows. Anything else is ignored with a
warning.

| Event | What happens |
| --- | --- |
| `wolves_howl` | The pack howls from the den direction; Cal can howl back (H) |
| `watcher_appears` | A bearded figure stands at `far_treeline` until looked at through the camera or for 4 s, then is gone |
| `black_bear_raid` | Night: a black bear tears at the cabin door; noise (air horn, shouting) drives it off |
| `lightning_storm` | A storm hits the plateau: thunder, strikes closing in; get below the treeline |
| `helicopter_arrives` / `helicopter_leaves` | Silo's helicopter lands at / leaves `helipad` |
| `widowmakers` | Wind in the burn: dead trees creak, then fall near Cal |
| `cougar_stalk` | The cougar starts stalking Cal (face it and shout to drive it back) |
| `wolverine_charge` | The wolverine bursts out of `mine_wolverine` |
| `bats_swarm` | Bats pour out of `mine_bats` |
| `mine_collapse` | Timbers give way behind Cal: dust, falling rock, the way back blocked |
| `gunshot` | A rifle shot close by |
| `hollis_mauled` | Off screen in the dark: a charge, screams, silence |
| `flash_flood` | The gorge floods: climb out at `gorge_climb_out` before the water rises |
| `radio_dies` | The radio stops working for the rest of the day |
| `cornice_break` | The snow edge breaks under Cal at `cornice`: a slide toward the drop |
| `rook_draws_bear` | Rook appears in the whiteout and leads M-31 away |
| `bear_moves_off` | Every bear out there walks off into the trees and stays away for the rest of the day (day 4, after Cal calls Ruth) |
| `vomit` | Cal is sick: the screen swims, a long beat of silence |

### Minigames

`first_aid_theo` (pack the wound, splint the arm), `clean_danny_wound`
(boil water, clean, dress). Each costs one `supplies`.

Stats in use: `ruth_trust` (starts 0), `rook_trust`, `june_trust`,
`supplies` (first aid uses left, starts 3).

## Characters: `data/characters.json`

```json
{"characters": [
  {"id": "ruth", "name": "Ruth", "color": "#f2c46d", "radio": true},
  {"id": "cal", "name": "Cal", "color": "#e8e4da"}
]}
```

`radio: true` puts static and a short delay on that speaker's lines.

## Dialogue: `data/dialogue/<id>.json`

A conversation is a graph of nodes. A node either says a line, offers
choices, or both (the line is said, then the choices appear).

```json
{
  "id": "day01_morning",
  "radio": true,
  "start": "hello",
  "nodes": {
    "hello": {"speaker": "ruth", "text": "Ashfall base to Cal, you on?", "next": "reply"},
    "reply": {
      "speaker": "cal", "text": "Here. Just reached the cabin.",
      "next": "ask"
    },
    "ask": {
      "speaker": "ruth", "text": "How's the place look?",
      "choices": [
        {"text": "Like nobody's been here for a year.", "next": "joke",
         "effects": [{"add": "ruth_trust", "value": 1}]},
        {"text": "Danny left in a hurry.", "next": "danny",
         "effects": [{"set": "asked_about_danny"}]},
        {"text": "Say nothing.", "silent": true, "next": "silence"}
      ],
      "timeout": 10, "timeout_next": "silence"
    },
    "joke": {"speaker": "ruth", "text": "...", "end": true},
    "danny": {"speaker": "ruth", "text": "...", "next": "end_line",
              "effects": [{"note": "Ruth changes the subject when Danny comes up."}]},
    "silence": {"speaker": "ruth", "text": "Cal? ... Okay. Radio check at seven.", "end": true}
  }
}
```

Node fields: `speaker` (character id), `text`, `next` (node id), `end`
(true ends the conversation), `choices`, `timeout` (seconds, for timed
choices: running out picks `timeout_next`), `effects`, `if` (skip the node
to `else` when the condition fails), `else`, `radio` (true or false: overrides
the conversation's `radio` for this line, such as someone standing beside Cal
during a radio call).

Choice fields: `text`, `next`, `effects`, `if` (hidden unless it holds),
`silent` (shown in italics; Cal says nothing).

Keep lines short (one or two sentences): they are subtitles on a radio.

## Days: `data/days/dayNN.json`

```json
{
  "day": 1,
  "date": "June 20",
  "card": "Day 1 · June 20",
  "subtitle": "Hike in",
  "start_place": "trailhead",
  "start_hour": 9.0,
  "end_hour": 22.0,
  "weather": "clear",
  "music": "calm",
  "items": ["radio", "map", "compass", "headlamp"],
  "on_start": [{"dialogue": "day01_arrive"}],
  "spawns": [
    {"type": "npc", "id": "june", "place": "june_gate", "talk": "day01_june"},
    {"type": "prop", "scene": "logbook", "place": "cabin_desk", "id": "logbook",
     "interact": "Read the logbook", "read": "logbook",
     "effects": [{"clue": "danny_out_aug14"}, {"dialogue": "day01_logbook"}]}
  ],
  "tasks": [
    {
      "id": "reach_cabin",
      "text": "Hike the trail to the research cabin",
      "steps": [
        {"text": "Follow the trail north to the cabin", "trigger": {"type": "reach", "place": "cabin_porch"}},
        {"text": "Call Ruth on the cabin radio", "trigger": {"type": "interact", "target": "cabin_radio"},
         "effects": [{"dialogue": "day01_morning"}]}
      ],
      "effects": [{"set": "day01_done"}]
    }
  ],
  "events": [
    {"id": "june_waves", "trigger": {"type": "reach", "place": "june_gate", "radius": 15},
     "effects": [{"dialogue": "day01_june"}]}
  ],
  "evening_call": "day01_evening",
  "end": {"text": "Sleep in the cabin", "trigger": {"type": "interact", "target": "cabin_bed"}}
}
```

Day fields:

- `start_place`, `start_hour`: where and when Cal wakes up or arrives. A
  day that starts within 200 m of the research cabin (the porch, the
  helipad) finds Cal's quads back at their spot beside it, wherever they
  were left the day before; a day that starts farther off (June's farm)
  leaves them where they were.
- `cabin_door`: optional, `open` or `shut`: how the day finds the research
  cabin's door (day 7: `shut`, so the note nailed to it faces the porch).
- `end_hour`: if the clock reaches this before the day's end trigger, the
  day still waits for the player; at night the world just gets dark.
- `weather`: `clear`, `haze` (August smoke), `storm` (thunder, rain),
  `snow`, `blizzard`.
- `music`: starting music mood, `calm`, `uneasy`, `tense`, `silent`.
- `items`: what Cal carries this day (see Items below).
- `on_start`: effects when the day begins (after the title card).
- `spawns`: things placed in the world for this day only.
- `tasks`: shown in the notebook's task page, in order. Each task's steps
  are done in order; only the current step's trigger is live. A task's
  `effects` run when its last step is done. Tasks run side by side unless
  a task has an `after` list of ids of tasks listed before it: then it
  only starts (shows, and its first step goes live) once those are all
  done, as the night waits for the day's work:
  `{"id": "night", "after": ["telemetry"], "steps": [...]}`.
- The clock waits for the story. Left running, it stops at the hour of an
  `hour` step that isn't live yet, and at the hour a step cuts to
  (`{"time": h}` in its effects) until that step is done. So dusk can't
  come before Cal has done what leads to it; the cut itself, or a jump
  such as sleeping, still moves the clock on.
- `events`: one-shot reactions to triggers, live all day, in any order.
  Optional `if` condition.
- `evening_call`: dialogue played when the end trigger fires (before sleep).
- `prologue` (day 1 only): the story so far, as title cards over black
  before the day's own card on a new game (not on Continue). Each card is
  `{"title": "...", "text": "..."}`; a card holds as long as its text
  takes to read, and any key skips them all.
- `end`: the trigger that ends the day. It only works once every task is
  done; before that the game says what is left.

### Map markers

The minimap and the field map mark where each current step points, worked
out from its trigger: `reach` marks the place; `interact` and `collect` the
target (a spawn's place, or the fixed object, followed if it moves); `talk`
the person, wherever they are; `photo` the subject's place, if it is a
spawn with one. Other triggers mark nothing. The first unfinished step (the
one the HUD shows) gets filled markers and the distance to it; other
tasks' steps get open rings. Once every step is done, the day's `end` is
marked the same way. Anything in the mine is marked at `mine_entrance`.

A step (or the `end`) can name its markers instead with an optional
`markers` list of place ids. They replace what the trigger would mark, and
an empty list marks nothing:

```json
{"text": "Take three bearings on AF-2 from the ridges",
 "markers": ["ridge_west", "ridge_east", "ridge_north"],
 "trigger": {"type": "telemetry", "collar": "AF-2", "bearings": 3}}
```

On a `telemetry` step, a marker is ticked off once a bearing on that collar
was taken within 40 m of it. The validator checks that every id is a place.

### Triggers

```json
{"type": "reach", "place": "cabin_porch", "radius": 6}       // walk within radius m (default 6)
{"type": "interact", "target": "cabin_radio"}                // press E on a spawn or fixed object id
{"type": "talk", "npc": "june"}                              // talk to a spawned npc
{"type": "dialogue_done", "id": "day01_june"}                // a conversation ended
{"type": "flag", "flag": "saw_bait_pile"}                    // a flag became true
{"type": "photo", "subject": "night_figure_print"}           // take a photo with the subject in frame
{"type": "collect", "target": "scat_sample_1"}               // pick up a spawned sample or item
{"type": "telemetry", "collar": "AF-2", "bearings": 3}       // take N bearings on a collar from spots 40 m+ apart
{"type": "locate", "collar": "AF-5", "radius": 40}           // reach a collar's real location
{"type": "hour", "hour": 19.5}                               // the clock passes this hour
{"type": "survive", "encounter": "bait_pile_bear"}           // an animal encounter ends with Cal alive
{"type": "minigame", "id": "first_aid_theo"}                 // finish a minigame
```

Steps go in order, but a step still counts what already happened earlier
the same day: an encounter survived, a photo with its subject, a one-time
thing used (`"once"` props, pickups, samples). So spraying the bear off
before "Back away from the bear" is live, or examining the collar before
its step, isn't lost. Events and the day's end only react to what happens
while they are live.

Every encounter animal also sets story flags the dialogue can follow:
`<encounter>_noticed` (it noticed Cal), `<encounter>_sprayed` (bear spray
reached it) and `<encounter>_survived` (it ended with Cal unhurt). List any
the story reads in `CODE_FLAGS` (scripts/content.gd) and
docs/story-flags.md. A bear sprayed off (or sent off with `bear_moves_off`)
stays away for the rest of the day, also after a reload.

### Spawn types

```json
{"type": "npc", "id": "hollis", "place": "outfitter_camp", "talk": "day03_hollis",
 "look": "outfitter"}
{"type": "prop", "scene": "rifle_shell", "place": "outfitter_camp", "id": "shell_camp",
 "interact": "Pick up the brass", "effects": [...], "once": true}
{"type": "prop", "scene": "trail_camera", "place": "gorge_cam_1", "id": "cam1",
 "interact": "Strap a trail camera here", "from_item": "trail_cameras",
 "effects": [{"set": "cam1_set"}]}
{"type": "collar", "id": "AF-2", "place": "den_area", "moving": true}
{"type": "subject", "id": "bait_pile_subject", "place": "bait_site_1", "scene": "bait_pile",
 "clue": "photo_bait_pile", "center": true, "facing": "burn_edge"}
{"type": "collar", "id": "AF-5", "place": "bait_site_1", "mortality": true,
 "near": "bait_pile_subject", "anchor": "collar"}
{"type": "animal", "kind": "grizzly", "id": "m31", "place": "bait_site_1",
 "state": "feeding", "encounter": "bait_pile_bear", "near": "bait_pile_subject", "anchor": "feed"}
{"type": "sample", "id": "scat_sample_1", "place": "gorge_scat_1", "clue": "fake_scat",
 "label": "Wolf scat?"}
{"type": "subject", "id": "hollis_truck", "place": "drill_road", "scene": "truck",
 "clue": "photo_hollis_truck"}
{"type": "pickup", "id": "danny_notebook", "place": "cabin_wall", "scene": "notebook",
 "interact": "Pry the loose board", "effects": [{"clue": "danny_notebook"}]}
```

- Where a spawn goes: by default at its place, and when several spawns
  share a place, the later ones spread out to free ground around it. Any
  spawn can say instead:
  - `center`: `true` puts it on the place's own spot; later spawns at that
    place go round it.
  - `near`: the id of a spawn listed earlier the same day (usually at the
    same place). It goes on free ground beside that one, or with `anchor`
    on one of that prop's anchors (see "Props available"): the bear on the
    bait pile's `feed`, the bag on its `bag`. An anchor at the prop's foot
    puts it on the ground, turned as the anchor is; one up on the prop puts
    it there, tilted with the prop. Not with `center` or `from_item`.
  - `facing`: a place name. The spawn is turned so its front looks toward
    that place (the bait pile shows its bag to the burn edge, where Cal
    comes from).
  - `mount`: a prop only. `cabin_door` hangs it on the research cabin
    door's outside face at eye height, where it swings with the door (day
    7's `raven_skull_door`). The `place` still names where it is, for the
    map and the step's markers (`cabin_door`).
- `npc.look`: `ranger`, `outfitter`, `old_woman`, `hermit`, `hiker`,
  `backpacker` (Mara), `pilot`, `geologist`, `suit`, `young_man`, `injured`.
- `npc.talk` and the day's tasks: someone a later step asks Cal to talk to
  won't talk before that step comes up. E on them says what comes first
  (`Not yet: ...`), or `npc.busy`, a line of its own (Caleb on the phone).
  People who share a `talk` conversation (Theo and Mara) have it once:
  talking to any of them counts as talking to each.
- `pickup.sound`: optional, the sound played on pick-up (default
  `sfx/paper_page_01`).
- `animal.kind`: `grizzly`, `black_bear`, `cougar`, `wolf`, `wolf_pack`,
  `elk`, `moose`, `raven_flock`, `mule_deer`, `wolverine`, `rattlesnake`,
  `mountain_goat`.
- June's farm goats are always in their pen at `june_pen` and are not a
  spawn kind. A photo of them has the subjects `goat` and `farm_goat`;
  `goat` is shared with the wild goats, so a photo task about the wild ones
  names `mountain_goat` or the spawn's id.
- `animal.state`: a starting state from the design doc's state tables
  (`unaware`, `feeding`, `stalking`, `howling`, ...).
- `prop.scene`: any scene name from the Props list below.
- `prop.read`: a book id (see "Books"). Using the prop opens the book's
  reading view. The prop can be used again and again (`once` is ignored);
  its `effects` run on the first read of the day only, so a dialogue plays
  while the book is open and a later read just opens the book.
- `prop.from_item`: an item id. Cal puts the prop up from their kit: until
  then a wooden stake with orange flagging tape stands at the place. E there
  (the `interact` prompt) with one of the items in the kit puts it up, a
  trail camera strapped to the stake at chest height, its lens angled
  across the nearest trail; with Cal's arms on screen when they can step up
  to it. That uses one of the items (the last one leaves the kit), runs
  `effects` and counts as an `interact` on the spawn's id. Without the item
  nothing goes up and a toast says why (`put_up_without` in
  `data/system_text.json`, by item). A flag set in `effects` is the way to
  make a step wait for it (`{"type": "flag", ...}` with `markers`), so the
  things can go up in any order. `once` is ignored.
- What Cal put up stays where they put it for the rest of the story (it is
  in the save): every later day it stands there, and a later day's prop
  with the same id (day 5's "Swap the SD card" on `cam1`) is that same
  thing, with that day's prompt and effects. Starting on a later day
  (`-- --day=N`) puts up everything the days before put up.

### Fixed objects

Always in the world, so `interact` triggers can name them without a spawn:
`cabin_radio`, `cabin_bed`, `cabin_door`, `food_locker` (research cabin),
`june_cabin_bed` (June's cabin), `rook_cabin_bed` (Rook's cabin),
`mine_entrance` (walk in to enter the tunnels), and from day 3 on `quad`
(Cal's quad, wherever it is parked; using it means getting on or off).

### Props available

`logbook`, `cabin_radio`, `bed`, `notebook`, `trail_camera`, `bait_pile`,
`elk_carcass`, `deer_cache`, `wolf_carcasses`, `collar_sack`, `cut_collar`,
`paw_bag`, `tent`, `torn_tent`, `campfire`, `food_cache`, `blood_trail`,
`skeleton`, `letter`, `raven_skull_note` (on the ground), `raven_skull_door`
(nailed to a door: give it `mount`), `supply_crate`, `helicopter`,
`truck`, `drill_rig`, `totem`, `wind_chimes`, `rifle_shell`, `sign`,
`lantern`, `snowed_elk`, `food_bag`, `log_seat` (a fallen log to sit on,
with a collider), `survey_map` (Ridgeline's lease map, pinned to a wall),
`card_reader` (the field laptop with the trail cameras' memory cards) and
`look_spot` (nothing at all: a spot to E at something the world already
has, such as the drill camp's own rig).

A place on a building's anchor that turns (`cabin_desk`, `cabin_desk_cards`,
`drill_trailer_map`, `drill_rig_front`) turns the first thing spawned there
as the anchor is turned: the survey map lies flat on the trailer's wall.

Anchors (for `near` + `anchor`): `bait_pile` has `feed` (where an animal
stands to eat, facing the heap), `bag` (on the heap's front slope, where
the `paw_bag` lies), `collar` and `shell` (on the ground near the heap,
for the dropped collar and the brass). The bait pile is tilted to the
slope it lies on.

### Items

`radio`, `map`, `compass`, `telemetry`, `camera`, `bear_spray`,
`headlamp`, `first_aid_kit`, `sample_kit`, `air_horn`,
`satellite_messenger`, `food_bag` (carried in Cal's hands until it goes in
the food locker, which takes it and sets `food_stored`), `trail_cameras`
(given with a count, `{"item": "trail_cameras", "count": 3}`: the hotbar
shows how many are left, and each one goes up on a prop with
`"from_item": "trail_cameras"`).

An item given with a `count` is carried several times over: the count is
in the save, each one put up uses one, and the last one leaves the kit. A
day's `items` list starts the kit afresh, without counts.

## Books: `data/logbook.json`

A book is read in a full-screen view of the open book: two facing pages of
ruled paper, each entry in its writer's handwriting. The only book is the
research cabin's logbook. It opens on the last written spread; A/D, the
arrow keys, the mouse's back/forward buttons, the wheel or a click on a
bottom page corner turn the pages, and E or Esc closes it.

```json
{
  "title": "Research cabin logbook",
  "desk": {"place": "cabin_desk", "interact": "Read the logbook"},
  "columns": {"date": "Date", "notes": "Remarks"},
  "hands": {
    "danny": {"who": "Danny Ames, last season's technician", "style": "print",
              "ink": "blue_ballpoint", "size": 16, "slant": 7, "narrow": 0.95,
              "spacing": 0.0, "wobble": 0.35, "pressure": 0.5}
  },
  "pages": [
    {"kind": "endpaper", "label": ["ASHFALL BASIN WOLF PROJECT", "Research cabin", "FIELD LOG"],
     "entries": [{"hand": "danny", "text": "Season start 6/30."}],
     "stains": [{"kind": "foxing", "x": 0.7, "y": 0.8, "size": 1.0}]},
    {"entries": [
      {"date": "6/30", "hand": "danny", "text": "Hiked in. Radio check OK. -DA"},
      {"hand": "danny", "text": "Didn't. -DA", "indent": 24}
    ]},
    {"entries": []}
  ]
}
```

- `desk`: where the book lies. The game puts it there every day as a prop
  (`scene` `logbook`, id `logbook`) with this `interact` prompt, so it can
  be read any day. A day that spawns its own `logbook` (day 1, for its
  effects) replaces that standing copy for the day.
- `columns`: the printed column headings at the top of each ruled page.
- `hands`: one per writer (or per pen). `who` is a note for writers only.
  - `style`: `print` (neat, quick print), `felt` (round, felt-tip),
    `scrawl` (a tight, cursive-ish hand). Each picks a handwriting font
    installed on the computer (macOS and Windows have some); without one the
    default font is drawn with more wobble and lean.
  - `ink`: `blue_ballpoint`, `black_ballpoint`, `red_ballpoint`,
    `green_felt`, `pencil`.
  - `size` (8 to 40, letter size at full scale), `slant` (degrees, -30 to
    30, positive leans right), `narrow` (0.5 to 1.5, letter width),
    `spacing` (-3 to 3, extra pixels between letters), `wobble` (0 to 1,
    how unsteady), `pressure` (0 to 1, how dark and heavy).
- `pages`: in order, left page first; two make a spread. Pages after the
  last written one stay blank and can still be turned to.
  - `kind`: leave it out for a ruled page; `endpaper` for the inside cover
    (left of the first spread), which shows a pasted `label` (its lines,
    printed: the first small, the last big) and its entries under the label.
  - `entries`: written in order down the page, one ruled line after another,
    a long entry wrapping onto the next lines. `date` goes in the date column
    (leave it out for a line added under an entry), `hand` names a hand,
    `text` is what is written: `~~words~~` crosses words out and
    `__words__` underlines them. `skip` leaves that many empty lines first,
    `indent` moves the text right (pixels; negative for left), `lift` raises
    it by that much of a line (-1 to 1; a squeezed line sits between rules).
  - `stains`: `coffee` (a mug ring), `water` (a dried water mark) or
    `foxing` (brown age spots), at `x`, `y` (0 to 1 across and down the page)
    with an optional `size` (1 is normal).

If a page's writing does not fit, the hands are drawn a little smaller on
that page; the validator checks that every entry names a known hand and that
every field is in range.

## Clues: `data/clues.json`

```json
{
  "clues": [
    {"id": "paws_in_bag", "title": "Four wolf paws in a bread bag",
     "kind": "photo", "text": "Found at the bait pile...", "points_to": ["poacher"]}
  ],
  "questions": [
    {"id": "who_cut_collar", "text": "Who cut AF-5's collar?",
     "answers": [
       {"id": "hollis", "text": "Hollis Pike", "needs": ["photo_hollis_truck", "jesse_testimony"]},
       {"id": "danny", "text": "Danny Ames", "needs": []}
     ],
     "correct": "hollis", "effects": [{"set": "solved_collar"}]}
  ]
}
```

`kind`: `photo`, `document`, `sample`, `data`, `testimony`, `object`.
An answer can only be chosen once all its `needs` clues are found.

## Endings: `data/endings.json`

```json
{
  "endings": [
    {"id": "report_everything", "title": "Report everything",
     "if": {"flags": ["report_emails", "report_hollis"]},
     "cards": ["The state wildlife agency...", "..."]},
    {"id": "protect_ruth", "title": "Protect Ruth", "if": {...}, "cards": [...]},
    {"id": "go_silent", "title": "Go silent", "cards": [...]}
  ],
  "epilogue": [
    {"if": {"flag": "rook_sacrificed"}, "card": "..."},
    {"if": {"flag": "saved_hollis"}, "card": "..."}
  ]
}
```

Endings are checked in order; the first whose `if` holds is played (the last
should have no `if`). Epilogue cards whose `if` holds follow it.

## The pack: `data/pack.json`

```json
{
  "title": "The Ashfall pack",
  "intro": "Six reintroduced gray wolves...",
  "wolves": [
    {"id": "AF-5", "role": "Two-year-old", "about": "A young wolf who roams...",
     "status": [
       {"tag": "alive", "text": "Collar heard with the pack."},
       {"if": {"clue": "af5_mortality"}, "tag": "mortality", "text": "..."},
       {"if": {"clue": "cut_collar_strap"}, "tag": "killed", "text": "..."}]}
  ]
}
```

The notebook's Pack tab lists each wolf with its role and status. A wolf's
status is the last entry whose `if` holds, so list them in story order; the
first has no `if`. Tags with their own colour: `alive`, `mortality`,
`collar dark`, `killed`.

## Voice

A line's recorded voice is `audio/voice/<dialogue id>/<node id>.ogg`
(for example `audio/voice/day01_june/n03.ogg`). When the file exists the
line plays it on the Voice bus and its subtitle stays up until it ends;
lines without one are shown for their reading time as before. Radio lines
are recorded with the radio sound already on them (the game still adds the
static and the click). The recordings are made by
`scripts/tools/voice/voice_lines.py` (see the README there) from each
speaker's voice in `data/voice_cast.json` and the direction below. Change a
line's text and its recording is out of date: run the tool again, and it
records only the lines that changed. A line that is only `...` (with no
sound tag) is not recorded.

## Voice direction: `data/voice_direction.json`

How each line is to be read when it is recorded with a speech engine
(Chatterbox, which has an emotion intensity and a pace, or Chatterbox Turbo,
which understands sound tags in the text). The game does not read this
file; the recording tools do. It is optional.

```json
{
  "version": 1,
  "lines": {
    "day02_howl": {
      "n01": {"intensity": 0.45, "pace": "slow", "style": "soft",
              "say": "[sigh] Okay. That's why I'm here.", "note": "moved, a happy breath out"}
    }
  }
}
```

Lines are keyed by the dialogue's `id`, then the node id. Every node with
`text` should have an entry.

- `intensity`: 0 to 1, how much emotion goes into the line. About 0.15 is
  flat or exhausted, 0.3 calm, 0.45 warm or wry, 0.6 worried or angry, 0.8
  frightened or pleading, 0.95 panic.
- `pace`: `slow`, `normal` or `fast`.
- `style`: `normal`, `soft` (quiet and close), `whisper` (hiding, in the
  dark) or `shout` (across a distance, or at an animal).
- `say` (optional): what is spoken, when it differs from the subtitle.
  Use it to spell out what an engine would misread (`AF-2` as `A F two`,
  `M-31` as `M thirty-one`, `Dr.` as `Doctor`), and for one sound tag where
  the sound happens: `[laugh]`, `[chuckle]`, `[sigh]`, `[cough]`, `[gasp]`,
  `[groan]`, `[sniff]`, `[clear throat]`, `[crying]` or `[shush]`. Apart
  from the tag and the spelling, `say` is the subtitle word for word.
  For an engine without tags, take the tag out before reading the line.
- `note` (optional): a few words of direction for a human reader.

The subtitle text in `data/dialogue/` is never changed for the voice. Change
a line's text and check its `say` still matches. The validator checks that
every entry names a line with text, that the values are in range, and that
tags come from the list above; a line in use with no entry is a warning.
