# Ashfall Basin game design doc

Dec 18, 2026 · @Kieran

## Pitch and pillars

**Ashfall Basin** is a first-person wilderness mystery. You play a wildlife field technician spending one summer tracking a reintroduced wolf pack in a remote mountain basin. One by one, the wolves’ radio collars go dark, and the only other person in the valley stops answering the radio.

It takes its tone from Firewatch: a lonely, beautiful landscape, a voice on the radio and a story told through small choices. It aims to beat it in three ways:

- **Real danger, not just dread.** Grizzlies, a cougar and the weather can actually hurt you. Every encounter follows real-world animal behavior, so the player learns to survive with real field-safety skills.
- **A mystery the player solves.** Clues come from your own research: telemetry readings, trail-camera photos, tracks and lab results. The player pieces them together in a field notebook instead of being told the answer.
- **Bigger climaxes.** Five set-piece sequences escalate to a finale in an early-season blizzard, with consequences that carry into one of three endings.

**Design pillars**

1. **Grounded.** Every task is something a real field biologist does, and every animal behaves like the real animal.
2. **Earned fear.** Threats are always signaled first by sound, sign or behavior. Players who read the signs survive.
3. **Your notebook is the story.** Clues, photos and theories live in the notebook, and the endings depend on what you choose to report.
4. **Small, polished, finished.** A 3 to 4 hour game with one handcrafted valley, built well, beats a huge game left unfinished.

**Target:** PC (Windows and Mac), keyboard and mouse plus controller, 3 to 4 hours, rated Mature (17+) for graphic animal kills, human injuries and disturbing scenes, with a “reduced gore” setting that fades or blurs the worst moments.

## Story: setting, characters and mystery

The central mystery: someone is killing the collared wolves to keep the basin’s den site off the record, because a protected den would block a mining lease. The killer, the man who uncovered it and the boss who looked away are all within radio range.

**Setting**

Ashfall Basin is a fictional 40-square-mile valley in the northern Rockies, named for an old wildfire. It holds a research cabin, a burned ridge of standing dead trees, a river gorge, alpine lakes, an abandoned 1920s silver mine and a high pass that snows in by late September. The season runs from June 20 to September 28.

**Characters**

| Character | Role | What they want | What they hide |
| --- | --- | --- | --- |
| Cal Navarro (player) | Field technician, 26, finishing a master’s thesis on the Ashfall pack | A clean data set and a job offer | Took the job without telling anyone they turned down a safer one |
| Dr. Ruth Okafor | Project lead, on the radio from base 40 miles away; funny, sharp, protective of Cal | To keep the project funded for one more season | The project’s main sponsor is the mining company, and she accepted that Danny “quit” without asking questions |
| Danny Ames | Last season’s technician, who supposedly quit in August | Proof of what he found | He never left the basin. He was hurt at a bait site and has been hiding in the old mine. |
| Hollis Pike | Local outfitter who runs “photography trips” through the basin; friendly, generous with advice | Cash from the mining company’s local fixer | Shoots collared wolves and sets illegal bait piles that draw a grizzly onto the research routes |

**The animals as characters**

- **The Ashfall pack:** six wolves (AF-1 to AF-6), each with a name, a collar and a personality the player learns from data. AF-2, the breeding female, is the emotional center.
- **M-31, “the Basin Boar”:** a large male grizzly made bold by bait piles. Not a monster: a dangerous animal people have taught to approach them.
- **The cougar:** never collared and rarely seen, known by tracks, kills and the feeling of being watched.

**How the mystery unfolds**

1. Collars go dark one at a time. The data says “mortality signal,” but the bodies are missing.
2. Trail cameras catch a figure at night carrying a pack. The player and Ruth suspect a poacher.
3. Danny’s old notebook, hidden in the cabin’s wall, maps bait piles and a den location he never reported.
4. The figure turns out to be Danny, alive, injured and paranoid. He believes Ruth is in on it.
5. Ruth’s emails, found at a resupply drop, show she knew about the sponsor’s pressure but not about the killings.
6. Hollis is the shooter. His “photography clients” are cover for checking bait sites.

## Supporting cast

Ten more characters cross Cal’s path, in person or on the radio. Each one carries a piece of the mystery, has a secret and can end up as an ally, a victim or a threat depending on the player’s choices.

| Character | Who they are | Where and when Cal meets them | Role in the story | Secret or twist | Payoff |
| --- | --- | --- | --- | --- | --- |
| Rook Abernathy | 60s, off-grid hermit in a hand-built cabin up the north fork for 22 years. Former smokejumper who survived the fire that gave the basin its name. Talks to ravens, traps, carves. | Seen watching through binoculars on day 2. Leaves a raven skull and a note on Cal’s door on day 7. Met face to face at his cabin on day 8. | The basin’s ghost. Locals say he killed a hiker in the 90s. He knows every trail, cave and game path. | He found Danny half-dead after the bear attack, dragged him to the mine and has kept him alive with food and herbs ever since. He trusts no one with a badge or a radio. | His trust unlocks a hidden route over the pass. In the finale he can draw M-31 away from Cal and Danny, at a cost to his own life. |
| June Whitlock | 74, last homesteader at the basin’s edge; gruff, sharp, keeps goats and a shotgun | Her cabin by the trailhead, days 1, 9 and 12 | Knows the old silver mine and the basin’s history; trades coffee and stories for news | Her older brother died in the mine’s 1931 collapse, and his body was never recovered. She will do anything to stop the mine reopening. | Gives Cal the hand-drawn mine map. In the storm, her cabin is the only shelter, if Cal earned her trust. |
| Theo and Mara Lindqvist | A young couple on an off-trail backpacking trip; Theo is reckless, Mara is careful | The river gorge, day 5 | Living proof that M-31 has lost its fear of people | Theo has been leaving food in camp to photograph the bear for social media. | On day 6, Theo is mauled at night. Cal finds the torn tent and must give field first aid and radio for an evacuation. |
| Pete “Silo” Varga | Contract helicopter pilot for resupply and emergencies; talkative, half-joking conspiracy theorist | Radio throughout, in person at the day 6 evacuation and the day 9 resupply | Comic relief, and the source of gossip about Danny’s “quitting” | He logged a flight taking Danny out of the basin that never happened, and the company paid him to do it. | Confesses if Cal shows him Danny’s notebook. His flight log becomes key evidence. |
| Caleb Ward | Field geologist for Ridgeline Minerals, taking core samples in the basin; polite, earnest | His drill camp on the alpine plateau, days 6 and 11 | The human face of the mine, who honestly believes it will bring jobs back to town | He has seen Hollis’s truck at night near the drill camp and kept quiet to protect his job. | Can be persuaded to hand over company emails linking the fixer to Hollis, or can warn Hollis that Cal is getting close. |
| Grant Sorensen | Ridgeline’s “community relations” director; clean truck, pressed jacket, warm smile | Waiting at the resupply drop on day 9; on the radio on day 11; at the trailhead in the ending | The real antagonist above Hollis: the fixer who pays for the killings and the fake flight log | He offers Cal a well-paid job, then makes clear what happens to people who refuse. | Arrested in the “Report everything” ending, or shakes Cal’s hand in “Protect Ruth.” |
| Jesse Pike | Hollis’s 19-year-old nephew, a camp hand on his “photography trips” | Hollis’s outfitter camp, days 3 and 11 | Nervous and clearly out of his depth | He helped dump the wolf carcasses and has nightmares about it. | Becomes a witness if Cal protects him, or flees and warns Hollis if Cal threatens him. |
| Dr. Priya Shah | Lab technician at the university, on the radio for sample results; nerdy and funny | Radio, days 5, 7 and 11 | Turns Cal’s samples into evidence | She discovers preservatives in the “wolf” scat and gets a threatening call from someone at Ridgeline. | Her lab report is the scientific proof. If Cal warns her in time, she copies the data off-site. |
| Bo Tran | Volunteer search-and-rescue leader from the nearest town; calm, ex-Army medic | Arrives with Silo on day 6; leads the search team on day 13 | Teaches Cal real first aid during the Theo evacuation | He was the one who found the hiker Rook was blamed for, and knows Rook didn’t do it. | Clears Rook’s name in the epilogue and decides whether the rescue team reaches Cal in time. |
| Warden Dale Kessler | State game warden covering five counties alone; tired, slow to act, decent | Radio on day 5, in person at the end | The official the evidence must reach | Not corrupt, just overstretched. The player is led to suspect him, a deliberate red herring. | Receives the evidence in the “Report everything” ending and makes the arrests. |

## Story beats by day

The game plays 13 days spread across the season, with short title cards skipping the time between. Tension climbs in steps, with a quiet day after each climax so the player can breathe.

| Day | Date | Main task | Story beat | Tension |
| --- | --- | --- | --- | --- |
| 1 | Jun 20 | Hike in, open the cabin, first radio check-in | June Whitlock waves Cal down at the trailhead and warns them off the old mine. Ruth’s voice on the radio. A logbook note: “Danny out Aug 14.” | Calm |
| 2 | Jun 24 | Telemetry tutorial: find AF-2’s signal from three ridges | The pack is healthy. Cal hears the whole pack howl at dusk. Through binoculars, a bearded man watches from the far treeline, then is gone. | Calm |
| 3 | Jul 3 | Set trail cameras along the river gorge | The morning resupply flight brings the project’s quad, parked by the cabin. Hollis and his nephew Jesse appear, friendly and helpful. Jesse won’t meet Cal’s eyes. AF-5’s collar sends a mortality signal. | Uneasy |
| 4 | Jul 9 | Hike to AF-5’s last location | **Climax 1: the bait pile.** Rotting elk quarters crawling with maggots, a cut collar strap and a bread bag holding four severed wolf paws. M-31 is feeding. Cal must back away without running. | High |
| 5 | Jul 18 | Retrieve camera cards, collect scat samples | Night photos show a limping figure. Cal meets Theo and Mara camped in the gorge with food in their tent. Warden Kessler, on the radio, is “three days out.” | Uneasy |
| 6 | Jul 22 | Visit the drill camp; then a night emergency | Cal meets Caleb Ward at the drill camp. **Climax 2: the mauling.** At 2 a.m., Mara screams over the radio. Cal hikes in the dark to a shredded tent and a blood trail, and finds Theo scalped with a broken arm. First aid until Silo’s helicopter lands at dawn. | Peak |
| 7 | Jul 27 | Survey the burned ridge at dawn | Quiet after the horror, until Cal finds a raven skull nailed to the cabin door with a note: “GO HOME BEFORE SNOW.” The cabin wall gives up Danny’s hidden notebook: bait maps and an unreported den. | Tense |
| 8 | Aug 5 | Follow Danny’s map to the den, at dusk | A cougar’s cache: a mule deer buried under pine needles, throat opened. **Climax 3: the stalk.** The cougar returns and follows Cal through the burn as light fades. Cal escapes into a ring of carved totems and bone wind chimes: Rook’s cabin. He lets Cal in, rifle in hand. | High |
| 9 | Aug 16 | Resupply drop, then June’s cabin | Grant Sorensen is waiting at the drop with a job offer. Ruth’s emails in the supply box reveal the sponsor’s pressure. June hands over the mine map, which routes through a ravine where five skinned wolf carcasses and a sack of smashed collars lie dumped. | Tense |
| 10 | Aug 29 | Explore the old silver mine | In a collapsed side tunnel: a 1931 miner’s skeleton and a letter, June’s brother. Deeper in: Danny, alive and feverish, kept going by food Rook leaves at the entrance, with an infected claw wound Cal must clean. He thinks Ruth is the enemy. | Very high |
| 11 | Sep 8 | Gather proof: Caleb’s emails, Jesse’s testimony, a photo of Hollis | **Climax 4: the setup.** Hollis catches Cal at a bait site at night and fires a warning shot. M-31 charges out of the dark and mauls Hollis. Cal chooses: save him or run. | Peak |
| 12 | Sep 26 | Get Danny and the evidence out before the pass closes | An early blizzard hits and the radio dies. If June trusts Cal, her cabin is shelter for the night. Wolves howl close by. | Very high |
| 13 | Sep 27 to 28 | Cross the pass in a whiteout | **Climax 5: the storm and the bear.** M-31, wounded by Hollis and starving, guards a frozen elk carcass on the only route. If Cal earned his trust, Rook appears out of the whiteout and draws the bear away, at a cost. The ending plays out here. | Peak |

**Endings (set by evidence in the notebook and three key choices)**

1. **Report everything.** Full evidence plus Ruth’s emails go to the state wildlife agency. The basin gets den protection, Hollis is charged and Ruth loses the project. Bittersweet, and the “true” ending.
2. **Protect Ruth.** Report Hollis but hold back the emails. The project survives with new funding and the den stays secret. Quietly compromised.
3. **Go silent.** Cal leaves with Danny and no report. Next spring, a radio check on AF-2’s frequency returns a mortality signal. Haunting.

A failed survival check never ends the run. It cuts to a hospital-room scene and reloads the last checkpoint with a voice note from Ruth.

**Choices that shape the ending**

- Ruth’s trust, built or broken in radio calls.
- Whether Cal saves Hollis after the mauling. Saving him costs time in the storm but earns a recorded confession.
- Whether Cal protects Jesse, which turns him into a witness.
- Whether Caleb hands over the company emails or tips off Hollis.
- Whether Silo confesses about the fake flight log.
- Whether June trusts Cal enough to shelter them in the blizzard.

**Gruesome moments**

The horror comes from what predators and people leave behind. Each scene is short, shown in first person, and always tied to a clue or a choice, never gore for its own sake.

| Day | Scene | What the player sees | Why it matters |
| --- | --- | --- | --- |
| 4 | The bait pile | Rotting elk quarters, flies and maggots, and four severed wolf paws in a bread bag | First proof that a person, not an animal, is killing the wolves |
| 6 | Theo’s mauling | A shredded tent, a blood trail into the brush, and Theo scalped with a bone through his forearm. Cal packs the wound and splints the arm in a first aid minigame. | Shows what a bait-habituated bear does, and raises the stakes for every later bear scene |
| 8 | The cougar cache | A mule deer half-buried under pine needles with its throat opened, still warm | Tells the player the cougar is close and will be back |
| 9 | The ravine dump | Five skinned wolf carcasses, including AF-5, and a sack of smashed collars. Cal throws up, and the radio goes quiet for a long beat. | The emotional gut punch: the pack the player learned to love |
| 10 | The miner’s skeleton | A 1931 skeleton pinned under collapsed timbers, holding a letter to his sister June | Connects June’s grief to the mine and gives her ending its weight |
| 10 | Danny’s wound | Claw wounds gone green and swollen. Cal cleans them with boiled water while Danny begs them not to look. | Shows how long Danny has been hiding, and how desperate he is |
| 11 | Hollis’s mauling | Heard more than seen: the charge, the screams and then silence. The flashlight beam finds the aftermath in pieces. | The poacher becomes the victim of the bear he created, and the player’s biggest moral choice |
| 13 | The frozen carcass | An elk frozen mid-collapse in the snow, half eaten, with M-31’s bloody tracks circling it | Final dread before the last confrontation |

**Gore design rules**

1. Hide more than you show. Sound, a flashlight beam and the aftermath are scarier than a full view.
2. The player is never forced to watch an animal kill a person on screen. Attacks happen in darkness, off camera or as sound.
3. The “reduced gore” setting replaces the worst shots with a blur or a cut and keeps every clue intact.

## The basin: terrain, zones and hazards

The valley itself is the third antagonist. Each of its nine zones has its own look, its own way to get hurt and its own animals, and the land changes as the season turns from summer heat to wildfire smoke to snow.

| Zone | What it looks like | Thrills and hazards | Animals | Story use |
| --- | --- | --- | --- | --- |
| Cabin Meadow and trailhead | The research cabin in a small yard closed in by thick conifer woods; wildflower meadow and a creek further out, and June’s goat farm | Safe home base, until a black bear raids the cabin on day 2 (the food-storage tutorial) | Black bear, mule deer, ravens | Radio calls, notebook, saves |
| Hollow River Gorge | A narrow slot canyon, log crossings, a waterfall with a cave behind it | Slippery logs and fast water. After the day 12 storm, a flash flood fills the gorge and Cal must climb out against a timer. | Moose in the shallows, dippers, otters | Trail cameras, Theo and Mara’s camp |
| The Burn | Miles of black, branchless dead trees over grey ash, pink-orange skies | “Widowmakers”: dead trees that crash down in the wind, with a creak before each one falls. Ash hides holes from burned-out stumps. | Cougar, woodpeckers, ravens | The cougar stalk, Danny’s den route |
| Lodgepole Deeps | Dense, dark forest where fog sits all day; every direction looks the same | Easy to get lost: the compass is the only reliable guide. Sound carries strangely, so footsteps seem to come from everywhere. | Owls, elk, the cougar | Rook’s cabin, ringed by carved totems and bone wind chimes |
| Talus Fields | Huge boulder slopes below the cliffs | Rockfall set off by mountain goats above; ankle-breaking gaps; rattlesnakes sunning on warm rocks | Mountain goats, marmots, pikas, rattlesnakes | Shortcut to the plateau; marmot whistles warn of predators |
| Glass Lakes plateau | Open alpine lakes above the treeline, wildly exposed | July lightning storms: when hair stands up and the radio crackles, Cal has about 60 seconds to get off the ridge. The lake’s edge ice breaks in the finale. | Mountain goats, golden eagles | Caleb’s drill camp |
| Elk Wallow | A boggy meadow of mud and tall grass | Sucking mud slows movement. During the September rut, bull elk bugle at night and charge anything near their herd. | Elk, wolves, sandhill cranes | The wolf den overlooks it; the pack hunts here |
| Silver Hollow Mine | 1920s tunnels with rotten timber supports, flooded shafts and rusted ore carts | Timbers that groan and collapse; vertical shafts hidden in the dark; bad air that dims the lantern flame, the cue to get out | Bats that swarm when disturbed, a wolverine living in a side tunnel | June’s brother’s skeleton, Danny’s hideout |
| Widow’s Pass | A high saddle with snow cornices over a sheer drop | Avalanche slopes, cornices that collapse under the player, whiteout that hides the edge, creeping hypothermia | M-31 | The final escape |

**How the land changes over the season**

- **June to July:** green and bright, with afternoon thunderstorms on the high ground.
- **August:** smoke from a distant wildfire turns the sky orange, cuts visibility and makes animals act strangely. Ash falls like snow.
- **September:** first frost, elk bugling at night, early dark, then the blizzard.

**Thrill set pieces built from the terrain**

1. **Lightning on the plateau (day 6):** a storm rolls in while Cal is at the drill camp. Crouch low between strikes and run for the treeline.
2. **Widowmaker run (day 8):** wind picks up in the burn as the cougar stalks, and dead trees start falling around Cal.
3. **The mine collapse (day 10):** a support timber gives way behind Cal and Danny, and they must find the old air shaft Rook told them about.
4. **Flash flood (day 12):** the gorge floods within minutes. Climb or drown.
5. **The cornice (day 13):** the snow edge breaks under Cal mid-escape, and they slide toward the drop while M-31 closes in.

## Core gameplay loop

Every field day is one loop; reading the signs keeps you alive:

```
Morning radio call -> Plan on the map -> Hike out -> Do the field task -> Read the signs?
  Read the signs? --safe--> Find a clue
  Read the signs? --wrong move--> Animal encounter (injury or checkpoint) --survive--> Find a clue
Find a clue -> Back before dark -> Evening call (notebook, choices) --next day--> Morning radio call
```

Each day runs the same loop with rising stakes: the radio sets a task, the player navigates and works in the field, and reading an animal’s warning signs decides whether the day brings a clue or an encounter. The evening call and notebook turn clues into choices that shape the next day.

## Field research tasks and tools

Every task is a small hands-on minigame drawn from real wildlife fieldwork, and each one can turn up a clue. No floating quest markers: the player navigates with a paper map, a compass and landmarks.

| Tool or task | How it plays | What it can reveal |
| --- | --- | --- |
| Radio telemetry | Hold up the antenna and sweep. The beep gets louder toward the collar. Take bearings from two or three spots and mark where they cross on the map. | Where a wolf is, or a collar sitting still (mortality signal) |
| Paper map and compass | Map in hand, the player orients by peaks, rivers and burn scars. Players can pencil their own marks. | Bait sites, the den, Danny’s routes |
| Trail cameras | Ruth sends three with the day 3 resupply (Cal carries them, the count on the hotbar). Strap each to its spot's stake, flagged with orange tape, chest high and angled across the trail. Days later, swap the SD card and flip through the photos back at the cabin. | Animals, the night figure, Hollis’s truck |
| Track and sign | Kneel, measure prints with a scale card and compare to a field guide. Read scat, hair and scratches on trees. | Which animal is nearby, and how fresh the sign is |
| Sample collection | Bag scat and hair with gloves, label them and log them. Lab results come back days later by radio. | A “wolf” sample that is really bait meat with preservatives |
| Camera (handheld) | Photos go straight into the notebook as evidence. | The proof used in the endings |
| Field notebook | Holds the map, photos, data, Ruth’s notes and Cal’s theories. The player links clues to answer questions such as “Who cut AF-5’s collar?” | Unlocks dialogue options and ending evidence |
| Radio check-ins | Morning and evening calls with Ruth, with timed dialogue choices. Silence is a choice too. | Ruth’s reactions and her trust, which shape the endings |

**Survival gear**

- **Bear spray:** one canister, with limited bursts and a range of about 8 m. Wind matters.
- **Headlamp:** the battery drains, and a dead light at night makes every sound scarier.
- **Air horn and voice:** making noise on blind corners prevents surprise encounters.
- **Satellite messenger:** used to send evidence in the final act, but it only works with clear sky.
- **Stamina and cold:** sprinting drains stamina. In the final act, cold slowly blurs the screen and slows movement until Cal warms up.
- **First aid kit:** gauze, a tourniquet, a splint and a water filter. Used in minigames to treat Cal’s own injuries, Theo’s mauling on day 6 and Danny’s infected wound on day 10. Supplies are limited, so using them on others is a real choice.

**The forest quad**

From day 3 Cal has the project’s quad, a red utility ATV with racks front and back and a field crate strapped on the back. It arrives with the morning resupply flight and waits by the cabin; after that it stays wherever Cal leaves it, from day to day and in saves.

- **Riding:** E gets on and off. W and S are gas and brake or reverse, A and D steer, and Cal can look around while riding. About 17 m/s (61 km/h) on a flat trail (seven times a walk), slower uphill, on grass, rock, snow or creek bed and over rough ground. It stalls and slides back on slopes steeper than 32°.
- **Headlights:** two halogen headlights light the trail about 40 m ahead. A toggle switch on the instrument pod between the handlebars turns them on and off, with a green lamp beside it: L while riding, or E on the switch on foot. They only shine while the engine runs, and the switch stays where Cal left it, in saves too.
- **Where it can’t go:** trees, rocks, logs and buildings stop it with a bump (there is no damage). It fords water up to 0.6 m deep but not the river’s deep channel or the lakes, so it crosses on the footbridges. It doesn’t fit through doors and won’t go into the mine.
- **Animals hear it:** the engine carries about 140 m. Prey bolts, and bears look up long before Cal is close, which adds to their warning signs and never replaces them.
- **No riding into encounters:** while an animal is stressed or charging, or within the encounter checkpoint range (110 m) of a story encounter’s animal, Cal kills the engine and goes on foot, and the quad won’t be ridden again until it’s clear. Every encounter is still met on foot, after its signs.

## Animal encounters and AI

The scares work because the animals follow real behavior: they warn before they act, and the correct field response works. Running from a grizzly or a cougar is always the wrong move, and the game teaches that early and fairly.

**Grizzly M-31 (state machine)**

| State | Signs the player sees and hears | Correct response | Wrong response |
| --- | --- | --- | --- |
| Unaware | Fresh tracks, torn logs, rotten-meat smell shown as a screen tint | Make noise, detour upwind | Walking in silently |
| Aware | Bear stands, sniffs, swings its head | Talk calmly, back away slowly, ready bear spray | Turning your back, running |
| Stressed | Huffing, jaw popping, swatting the ground | Hold still, keep talking, spray at close range | Sprinting, which triggers a chase |
| Bluff charge | Charges and stops short, then retreats | Stand firm, spray if within 8 m | Running |
| Defensive attack | Contact | Drop flat, cover the neck and hold still (a QTE, quick-time button prompt, for breath control) | Fighting back |

Each state change is driven by distance, the player’s noise and movement, line of sight, wind direction and whether food or bait is nearby.

**Cougar (stalker AI)**

- It follows just outside the light, moving between cover points chosen to stay out of the player’s view.
- Cues: a snapped branch behind you, birds going silent, a shape in your peripheral vision that is gone when you turn.
- If the player faces it, stands tall and shouts, it backs off. If the player turns away for too long, it closes in. If it attacks, the player must fight back, which is the opposite of the grizzly rule.

**Wolves (atmosphere, not enemies)**

- Howls at dusk that react to the player howling back, glimpses at long range and a den scene with pups.
- They never attack. Their danger is emotional: the player learns to love them, then finds their cut collars.

**Other wildlife (every one can hurt you or warn you)**

| Animal | Where | What makes it scary or thrilling | Correct response |
| --- | --- | --- | --- |
| Black bear | Cabin Meadow | Breaks into the cabin on night 2, tearing the screen door off while Cal hides in the loft. Teaches food storage. | Make noise, look big, fight back if attacked (the opposite of the grizzly rule) |
| Moose | Hollow River Gorge, Elk Wallow | A cow with a calf blocks the log crossing. Ears back and raised neck hair mean a charge is coming. | Retreat and put a tree between you and the moose |
| Bull elk (rut) | Elk Wallow, September | Bugling in the dark sounds like screaming. A bull charges if Cal crosses between it and the herd. | Give the herd a wide berth, move away from the bull’s line |
| Wolverine | Silver Hollow Mine | Small but ferocious. It explodes out of a side tunnel snarling, defending a cache, in the game’s one true jump scare. | Back out of the tunnel slowly; never corner it |
| Bats | Silver Hollow Mine | Hundreds pour out at once when the lantern hits the ceiling, blinding and disorienting | Crouch and wait, cover the lantern |
| Mountain goats | Talus Fields, cliffs | Knock rocks loose above the player. One blocks a narrow ledge and lowers its horns. | Listen for clatter, wait for the goat to pass, never push past on a ledge |
| Rattlesnake | Talus Fields, warm rocks | The buzz comes from somewhere close, and the player has to find where | Freeze, locate it, step back and go around |
| Ravens | Everywhere, mostly the Burn | Circling ravens lead to carcasses. Some of them follow Rook, and their arrival means he is near. | Follow them, if you want to know what’s dead |
| Golden eagle | Glass Lakes plateau | Dives on a mountain goat kid at the cliff edge, a wild nature moment that is beautiful and brutal | Watch; it’s a reward for climbing high |
| Marmots and pikas | Talus Fields | Sharp alarm whistles warn of a predator nearby, a friendly early warning system | Stop, scan and listen |

**Fair scares, the rules**

1. Every threat has at least two signs before it reaches the player.
2. Music never lies: it only rises when a real threat is near.
3. Jump scares are rare and always followed by a real decision.

## Look, sound and feel

The look is painterly and illustrated, in the spirit of Firewatch: flat or gently graded colors with soft cel-style light bands, big gradient skies with simple painted clouds and a glowing sun, colored shadows, and strong height and distance fog that flattens far ridges into layered silhouettes. The forests are dense and alive: mixed conifers and aspen stands over ferns, shrubs, grass, wildflower drifts, fallen logs and mossy rocks. It should read as a real Rocky Mountain valley at a glance; simple shapes and untextured surfaces keep it achievable for one person with Claude Code and let it hold 60 frames per second on a MacBook Air. An earlier realistic look (photo-scanned textures) stays available as a setting.

**Visual style**

- **Palette shifts with the story:** warm golds and greens in June, smoky oranges as wildfire haze drifts in during August, then cold blue-grey for the September storm.
- **Lighting does the work:** a full day-night cycle, long shadows at dusk and near-total darkness at night lit only by the headlamp.
- **Fog as a storytelling tool:** distance fog hides the far valley until the player climbs, and ground fog in the gorge limits sight during the cougar sequence.
- **The burn:** black standing trees against a pink-orange sky is the game’s signature image.
- **First-person hands:** visible hands hold the antenna, map, compass and camera, with no floating interface where possible.

**Sound (half the fear lives here)**

- **Layered ambience:** wind, river, insects and birds change by zone and time of day.
- **Silence as a warning:** birds and insects go quiet near a predator.
- **Positional animal audio:** huffing, branch snaps and footsteps placed in 3D, so headphones are recommended.
- **Telemetry beeps** that get louder and faster as the antenna points closer, which doubles as tension when tracking a mortality signal.
- **Adaptive music:** sparse acoustic guitar and piano in calm moments, low strings and pulses that rise with threat level, and full silence before each climax.
- **Radio voices** with light static and a slight delay. Voice acting can wait; start with text plus radio sound, then record voices last.

**Feel**

- Footstep sounds and speed change with the surface: gravel, snow, river crossings and ash.
- Climbing and sliding on steep slopes, with a stumble animation when sprinting downhill.
- Breathing that grows louder as stamina drops or fear rises.

## Tech stack and architecture

Build it in Godot 4 with GDScript. Godot is free, its scenes and scripts are plain text files that Claude Code can read and edit directly, and it handles first-person 3D games of this size well.

**Stack**

| Piece | Choice | Why |
| --- | --- | --- |
| Engine | Godot 4, pinned to the newest version the terrain addon supports. Godot 4.8 came out on Dec 10, 2026 ([Linux Compatible](https://www.linuxcompatible.org/story/godot-48-stable-release-putting-all-the-pieces-together-lands-december-10-2026/)); if the addon lags, use 4.7. | Free, MIT licensed, text-based project files |
| Language | GDScript | Simple, well documented, quick for Claude Code to iterate on |
| Terrain | [Terrain3D](https://godotengine.org/asset-library/asset/5572), version 1.1.0 for Godot 4.5 and later | Sculpting, texture painting and foliage instancing for a 40-square-mile-feel valley |
| Renderer | Forward+ | Best lighting, fog and shadows for the painted look |
| Dialogue | A small custom JSON dialogue system | Full control, easy for Claude Code to generate and test |
| Version control | Git and GitHub, with Git LFS for large art and audio files | Undo any mistake Claude Code makes |

**Core systems (Godot autoload singletons)**

- `GameState`: current day, flags, evidence collected, Ruth’s trust score, ending logic.
- `SaveSystem`: checkpoint saves to JSON at the start of each day and before each climax.
- `TimeOfDay`: sun angle, sky color, fog and ambient sound by hour.
- `TaskManager`: each day’s tasks, their steps and completion triggers.
- `DialogueRunner`: radio calls from JSON files, with timed choices and the radio static effect.
- `Notebook`: clues, photos, map marks and the clue-linking board.
- `AudioDirector`: ambience layers, the silence-near-predators rule and adaptive music intensity from 0 to 3.
- `ThreatDirector`: decides when animals spawn and keeps scares fair (two signs before every threat).

**Gameplay scenes**

- `Player`: first-person controller with stamina, footstep surfaces, held-item system and fear breathing.
- `Items`: telemetry receiver, map, compass, camera, bear spray, headlamp and radio, each a scene with a shared interface. Some things Cal carries are put up in the world instead of used in hand, such as the day 3 trail cameras.
- `Animals`: grizzly, cougar, wolf, moose and snake, each with a state machine script and Godot’s navigation agents.
- `Zones`: cabin, river gorge, burned ridge, alpine lakes, silver mine and high pass, each loaded as a sub-scene.

**Project layout**

```
ashfall-basin/
  project.godot
  CLAUDE.md            # rules and conventions for Claude Code
  addons/terrain_3d/
  autoload/            # GameState, SaveSystem, TimeOfDay, ...
  scenes/player/ items/ animals/ zones/ ui/
  scripts/
  data/dialogue/       # day01_morning.json, ...
  data/tasks/          # day01.json, ...
  data/clues.json
  art/models/ textures/ shaders/
  audio/ambience/ animals/ music/ voice/
  tests/               # GUT unit tests for state and save logic
```

## Build plan for Claude Code

Build one great vertical slice first: the day 4 bait pile with M-31, fully polished. If that scene is scary and fun, the rest of the game is mostly more of the same. Each milestone ends with something playable, committed to Git.

1. **Setup.** Install Godot and Git, create the project and a GitHub repo, add Terrain3D and write `CLAUDE.md` with the rules from the kickoff prompt.
   - Done when: an empty project opens, runs and is on GitHub.
2. **A walk in the woods.** First-person controller, a 1 km test terrain with trees, day-night cycle, fog, footsteps by surface and layered ambience.
   - Done when: walking around for five minutes feels good and runs at 60 frames per second.
3. **Field tools.** Telemetry receiver with directional beeps, paper map and compass, handheld camera and a basic notebook.
   - Done when: the player can find a hidden collar using bearings alone.
4. **Core systems.** GameState, SaveSystem, TaskManager, the JSON radio dialogue system and the AudioDirector with silence near predators.
   - Done when: a full day 1 plays from radio call to save, with one dialogue choice that changes a flag.
5. **Vertical slice: the bait pile.** Grizzly state machine, bear spray, the bait pile scene with its gore, adaptive music and the ravens that lead the player there.
   - Done when: three friends play it cold, two say it scared them and none get confused about what to do.
6. **Valley blockout.** All nine zones in rough grey shapes at full scale, with paths, navigation meshes and zone loading.
   - Done when: the player can hike from the cabin to Widow’s Pass.
7. **Act 1: days 1 to 5.** June, Hollis, Jesse, Theo and Mara, the black bear break-in, trail cameras and samples.
8. **Act 2: days 6 to 10.** Theo’s mauling and first aid, the lightning storm, the cougar stalker, Rook’s cabin, the ravine dump, the mine with the wolverine, bats and the collapse, and Danny.
9. **Act 3: days 11 to 13.** Hollis’s mauling and the save-or-run choice, Sorensen, the flash flood, the blizzard, the cornice and the final bear, plus all three endings.
10. **Art pass.** Material and lighting polish, seasonal color palettes, foliage, smoke and snow effects, props and lighting per act.
11. **Audio pass.** Animal sounds, adaptive music, radio voices (text first, voice actors last).
12. **Polish and release.** Settings (reduced gore, subtitles, controls), performance, a bug bash, two rounds of outside playtests and Windows and Mac builds.

**How to work with Claude Code**

- One milestone per session, and one feature per request. Ask it to plan first, then build.
- Run the game after every change. Godot errors pasted back to Claude Code get fixed fastest.
- Commit to Git after anything that works, so a bad change is one command to undo.
- Keep all story text in the `data/` JSON files, so the writing can be edited without touching code.
- Use Opus at high effort for systems and animal AI, and Sonnet at medium effort for content such as dialogue files and task data.

**Realistic timeline:** working part-time around classes, expect roughly 2 months for the vertical slice and 8 to 12 months for the full game.

## Scope, assets and risks

Claude Code can write nearly all of the code, shaders, dialogue files and tools. What it can’t make well is detailed 3D models, animal animations and recorded sound, so those come from free asset libraries or hired help.

**Where the assets come from**

| Need | Source | Notes |
| --- | --- | --- |
| Trees, rocks, props | Free CC0 photo-scanned assets from Poly Haven and ambientCG, with game-ready trees built from their textures | Check that each pack’s license allows commercial use |
| Animal models and animations | Low-poly animal packs, or a commissioned artist for M-31 and the cougar | The two hero animals deserve paid custom work, with run, stalk, stand and attack animations |
| Human characters | Stylized character packs plus free motion-capture animation libraries | NPCs can stay mostly off screen or at a distance, which saves a lot of work |
| Sound effects | Freesound and paid sound libraries | Licenses vary; log every file and its license in `audio/CREDITS.md` |
| Music | A student composer, or a royalty-free library | Adaptive music needs separate layers (stems) for each intensity level |
| Voices | Text with radio sound first; voice actors at the very end | Student actors are a good fit for a portfolio project |

**Biggest risks**

| Risk | Why it matters | How to handle it |
| --- | --- | --- |
| Scope creep | Thirteen days, nine zones and eleven characters is a lot for one person | Finish the vertical slice first. Cut zones before cutting polish. |
| Animal animation quality | A stiff bear kills the fear instantly | Budget money here first; hide imperfections with darkness, fog and sound |
| Getting lost in the open world | Map-and-compass navigation can frustrate players | Strong landmarks, ravens and trails that nudge without markers, plus an optional hint setting |
| Performance | Dense forest, fog and many animals strain older laptops | Level-of-detail models, foliage culling and graphics presets from day one |
| Too close to Firewatch | Copying its look or story would undercut the game and could cause legal trouble | Keep the characters, story, art and title original. The shared ideas (a remote job, a radio voice) are genre, not copying. |
| Gore that feels cheap | Shock without purpose gets old fast | Follow the gore rules: every gruesome scene carries a clue or a choice |

## Kickoff prompt for Claude Code

Export this doc as Markdown, save it in the project as `docs/design.md`, then paste the prompt below into Claude Code to start milestone 1.

```
We are building "Ashfall Basin," a first-person wilderness mystery game in Godot 4 with GDScript. The full design is in docs/design.md. Read it completely before doing anything.

First, create CLAUDE.md in the project root with these rules:
- Engine: Godot 4 (pin the newest version Terrain3D supports), GDScript only, Forward+ renderer.
- Follow the folder layout in the design doc's "Tech stack and architecture" section.
- All story text, dialogue, tasks and clues live in JSON files under data/, never hard-coded.
- Core systems are autoload singletons: GameState, SaveSystem, TimeOfDay, TaskManager, DialogueRunner, Notebook, AudioDirector, ThreatDirector.
- Every animal uses a state machine script with the states and signs listed in the design doc. Every threat must give at least two signs before it reaches the player.
- Use static typing in GDScript, signals over direct references between systems, and small scenes with one job each.
- Write GUT unit tests for GameState, SaveSystem and TaskManager logic.
- After each feature: run the project, fix any errors, and tell me how to test it by hand.
- Never delete or overwrite art or audio files without asking me first.

Then do milestone 1 (Setup) and milestone 2 (A walk in the woods) from the "Build plan for Claude Code" section:
1. Plan the work and show me the plan before writing code.
2. Set up the project, Git with LFS for art and audio, and the Terrain3D addon.
3. Build the first-person controller with stamina, footstep sounds by surface and head bob I can turn off.
4. Build a 1 km test terrain with placeholder trees, a day-night cycle, distance fog and layered ambient sound.
5. Add a debug overlay showing frames per second, time of day and the current surface.

Stop when milestone 2's "done when" check is met, and give me a short list of what to test.
```

**For each later milestone,** start a new Claude Code session with: “Read docs/design.md and CLAUDE.md, then plan milestone N from the build plan. Show me the plan before writing code.”
