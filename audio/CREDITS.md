# Audio credits

## Kenney (https://kenney.nl), CC0

Public domain: free for commercial use, no attribution required.

| Folder | Files | Kenney pack |
|---|---|---|
| `sfx/footsteps/grass/` | `footstep_grass_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/snow/` | `footstep_snow_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/wood/` | `footstep_wood_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/rock/` | `footstep_concrete_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/ash/` | `footstep_carpet_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/land/` | `impactSoft_heavy_000-004.ogg` | Impact Sounds |
| `sfx/footsteps/dirt/` | `footstep00-09.ogg` | RPG Audio |

## Voices (`voice/`)

Made for this project on this computer by `scripts/tools/voice/voice_lines.py`
(see the README there); no voice actor's recording was used. Each character's
voice comes from a Kokoro voice (Kokoro-82M, Apache 2.0, by hexgrad), and the
lines are performed by Chatterbox and Chatterbox Turbo (MIT, by Resemble AI).
Whisper (`faster-whisper`, MIT) checks each take. Chatterbox adds Resemble
AI's inaudible Perth watermark, which marks the audio as machine-made; it is
left in.

## Placeholders made for this project

Synthesized by `scripts/tools/generate_placeholder_audio.gd`, to be replaced by
recorded sound later:

- `ambience/wind_loop.wav`, `ambience/creek_loop.wav`, `ambience/crickets_loop.wav`
- `animals/bird_song_00-05.wav`, `animals/owl_hoot_00-01.wav`
- `sfx/footsteps/gravel/gravel_step_00-04.wav`, `sfx/footsteps/water/water_step_00-04.wav`
- `sfx/player/breathing_loop.wav` (no longer used; replaced by `sfx/player/breathing_tired_loop.ogg`)

## Freesound (CC0)

Downloaded as Freesound high-quality previews (Ogg Vorbis) via the Freesound API, filtered to Creative Commons 0. Processed with ffmpeg.

| Repo file | Freesound sound name | Author | Link | License | Processing |
|---|---|---|---|---|---|
| `ambience/blizzard_loop.ogg` | Wind__Artic__Cold.wav | cobratronik | https://freesound.org/s/117136/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/campfire_loop.ogg` | Campfire 01 | HECKFRICKER | https://freesound.org/s/729395/ | Creative Commons 0 | cut to 90s, faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/cave_drips_loop.ogg` | Water Dripping in Cave.wav | Sclolex | https://freesound.org/s/177958/ | Creative Commons 0 | cut to 60s, faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/creek_small_loop.ogg` | Medium strength stream flowing - Loopable! | CheatinSloth | https://freesound.org/s/770482/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/forest_day_loop.ogg` | Birds in the Slovenian Forest - Looped | GammaGool | https://freesound.org/s/850505/ | Creative Commons 0 | cut to 60s, faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/forest_night_loop.ogg` | Forest At Night Ambience | fribergmusic2024 | https://freesound.org/s/719558/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/rain_loop.ogg` | Rain Indoor Cabin (loop) | PhilllChabbb | https://freesound.org/s/232731/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/river_loop.ogg` | River_01.wav | MarcMatthewsMusic | https://freesound.org/s/420554/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `sfx/player/breathing_tired_loop.ogg` | Male_Breath_Fast_Loop_Stereo.wav | Nox_Sound | https://freesound.org/s/554907/ | Creative Commons 0 | high-pass 90 Hz, low-pass 6.5 kHz, normalized to -22 LUFS, converted to ogg |
| `ambience/stove_crackle_loop.ogg` | Fireplace Crackles | WavJunction.com | https://freesound.org/s/512685/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/thunder_01.ogg` | Rumble | WavJunction.com | https://freesound.org/s/512687/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `ambience/thunder_02.ogg` | thunder.rumble.ogg | xUMR | https://freesound.org/s/486557/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `ambience/thunder_03.ogg` | Thunder 2.aif | davidhrivnak | https://freesound.org/s/328391/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `ambience/thunder_04.ogg` | Rolling_Distant_Thunder_In_Heavy_Rain_06 | BlondPanda | https://freesound.org/s/778374/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `ambience/waterfall_loop.ogg` | Ambiance_Waterfall_Loop_01.wav | Nox_Sound | https://freesound.org/s/511078/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/wind_strong_loop.ogg` | Ambiance_Wind_Strong_Warehouse_Loop.wav | Nox_Sound | https://freesound.org/s/591664/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `ambience/wind_trees_loop.ogg` | Wind in Cottonwood Trees Utah WAV.mp3.wav | Danjocross | https://freesound.org/s/579249/ | Creative Commons 0 | cut to 90s, faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `animals/bats_swarm_01.ogg` | bat sounds | pillonoise | https://freesound.org/s/320721/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/bear_jaw_pop_01.ogg` | Chattering Teeth | danlucaz | https://freesound.org/s/517676/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/bear_scratch_door_01.ogg` | Clawing or Scratching at wood | Wigglesworth | https://freesound.org/s/830466/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/cougar_growl_01.ogg` | mountain lion growl | redaxoid | https://freesound.org/s/881060/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/cougar_scream_01.ogg` | Cat Screams | StormMiguel | https://freesound.org/s/191938/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/elk_bugle_01.ogg` | elk.1.wav | lwdickens | https://freesound.org/s/263489/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/elk_bugle_02.ogg` | elk.3.wav | lwdickens | https://freesound.org/s/263487/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/flies_buzz_loop.ogg` | Flies.wav | PuzzleAudio | https://freesound.org/s/440809/ | Creative Commons 0 | cut to 30s, faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_bleat_01.ogg` | Goats - Goat Bleat; Close Perspective, Take 2 | TheKingOfGeeks360 | https://freesound.org/s/842307/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_bleat_02.ogg` | Goat Baa.mp3 | satoristudios3 | https://freesound.org/s/677217/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_bleat_03.ogg` | goat2.mp3 | saha213131 | https://freesound.org/s/691476/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_bleat_04.ogg` | Nigerian Dwarf Buck Goat | satoristudios3 | https://freesound.org/s/677220/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_bleat_05.ogg` | Goats - Goat Bleat; Medium Perspective | TheKingOfGeeks360 | https://freesound.org/s/878895/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_kid_bleat_01.ogg` | Goats - Kid Bleat, Close Perspective | TheKingOfGeeks360 | https://freesound.org/s/792534/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_kid_bleat_02.ogg` | Goats - Kid Bleat, Medium Perspective, Take 2 | TheKingOfGeeks360 | https://freesound.org/s/847406/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/goat_kid_bleat_03.ogg` | Goats - Kid Bleat, Close Perspective, Take 2 | TheKingOfGeeks360 | https://freesound.org/s/847405/ | Creative Commons 0 | high-passed at 90 Hz, silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_growl_01.ogg` | Bear Angry Growl | celldroid | https://freesound.org/s/763026/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_growl_02.ogg` | bear_mad.wav | Asteroiderer | https://freesound.org/s/439441/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_growl_03.ogg` | move and growl grizzly bear | Nivatius | https://freesound.org/s/519596/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_huff_01.ogg` | snort.WAV | simonjeffery13 | https://freesound.org/s/179312/ | Creative Commons 0 | pitched down (x0.75), silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_huff_02.ogg` | Horse(snort)_1.wav | o_ciz | https://freesound.org/s/475480/ | Creative Commons 0 | pitched down (x0.7), silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_huff_03.ogg` | snort.wav | Reitanna | https://freesound.org/s/253777/ | Creative Commons 0 | pitched down (x0.6), silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_roar_01.ogg` | Roar.wav | waxsocks | https://freesound.org/s/410343/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/grizzly_roar_02.ogg` | Angry Beast.wav | husky70 | https://freesound.org/s/170454/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/marmot_whistle_01.ogg` | Hoary marmot whistles | SoundsLikeYukon | https://freesound.org/s/822939/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/owl_hoot_real_01.ogg` | owl.wav | Anthousai | https://freesound.org/s/398734/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/owl_hoot_real_02.ogg` | Owl Hoot | Breviceps | https://freesound.org/s/465697/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/rattlesnake_rattle_loop.ogg` | edited 3- rattlesnake.wav | logee72 | https://freesound.org/s/559759/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `animals/raven_call_01.ogg` | Raven.mp3 | Bidone | https://freesound.org/s/66763/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/raven_call_02.ogg` | Raven 2.mp3 | Bidone | https://freesound.org/s/67356/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/raven_call_03.ogg` | raven x3 | nielstii | https://freesound.org/s/346318/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/raven_call_04.ogg` | Raven at Marsh Lake | SoundsLikeYukon | https://freesound.org/s/758707/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/songbirds_day_loop.ogg` | Forest_Birds (loop) 02.wav | VKProduktion | https://freesound.org/s/231537/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `animals/wolf_howl_01.ogg` | Wolf howl | NaturesTemper | https://freesound.org/s/398430/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/wolf_howl_02.ogg` | Howl of the night | kiwisarecool | https://freesound.org/s/203342/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/wolf_howl_03.ogg` | 22_Lobo_aullando.wav | JoseAgudelo | https://freesound.org/s/472402/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/wolf_pack_howl_01.ogg` | Adult and young wolves howling far away | Sacha.Julien | https://freesound.org/s/753896/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/wolf_pack_howl_02.ogg` | Wolves : induced howling by humans 2 | Sacha.Julien | https://freesound.org/s/753890/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `animals/woodpecker_01.ogg` | CourtshipDrummingOfWoodpecker.wav | JKata | https://freesound.org/s/620236/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `music/calm_01.ogg` | TheEternalLighthouse - a soft slow piano with basic chords and Rythm for my book promo video | jcmbo369 | https://freesound.org/s/819108/ | Creative Commons 0 | faded 0.5s/2.0s, normalized to -18 LUFS, converted to ogg |
| `music/calm_02.ogg` | Relaxing piano-AR22-2_43 | AngeloRizzo | https://freesound.org/s/717150/ | Creative Commons 0 | faded 0.5s/2.0s, normalized to -18 LUFS, converted to ogg |
| `music/calm_03.ogg` | Becalmed chorus mix2 | Bigvegie | https://freesound.org/s/614882/ | Creative Commons 0 | faded 0.5s/2.0s, normalized to -18 LUFS, converted to ogg |
| `music/ending_01.ogg` | Hope ( Music sad melody ) | PSOVOD | https://freesound.org/s/417928/ | Creative Commons 0 | faded 0.5s/2.0s, normalized to -18 LUFS, converted to ogg |
| `music/tense_loop.ogg` | Movie Strings LOW – Cinematic Ambient Sound Design | ManDaKi | https://freesound.org/s/876175/ | Creative Commons 0 | faded 0.1s/0.1s, normalized to -18 LUFS, converted to ogg |
| `music/threat_loop.ogg` | Action music loop with dark ambient drones | burning-mir | https://freesound.org/s/155139/ | Creative Commons 0 | faded 0.1s/0.1s, normalized to -18 LUFS, converted to ogg |
| `music/uneasy_loop.ogg` | Ambient Drone - f240t8whodfgz by CVLTIV8R.wav | CVLTIV8R | https://freesound.org/s/799338/ | Creative Commons 0 | faded 0.1s/0.1s, normalized to -18 LUFS, converted to ogg |
| `sfx/air_horn_01.ogg` | Industrial Air Horn | mcpable | https://freesound.org/s/131930/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/bear_spray_hiss_01.ogg` | Spray_Can_Hiss.wav | michael_grinnell | https://freesound.org/s/464424/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/board_pry_01.ogg` | crowbar.wav | drewkelly | https://freesound.org/s/171995/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/body_thud_01.ogg` | goblin-fall.mp3 | Kneeling | https://freesound.org/s/502553/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/branch_snap_01.ogg` | Crack of branch 3.wav | deleted_user_2104797 | https://freesound.org/s/164472/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/branch_snap_02.ogg` | branch breaking forest twig snap crunch.wav | kyles | https://freesound.org/s/452570/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/branch_snap_03.ogg` | few small branches snapping, close up, high frequency,H6.wav | Bini_trns | https://freesound.org/s/354103/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/branch_snap_04.ogg` | pencil snap break wood crack fruit stem branch twig.flac | kyles | https://freesound.org/s/637746/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/camera_shutter_01.ogg` | Contarex camera shutter.wav | Tonik1105 | https://freesound.org/s/520684/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/cloth_rustle_01.ogg` | Jacket Rustle_Aggressive 2.wav | jaredpass24 | https://freesound.org/s/235243/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/collapse_01.ogg` | Rockslide_1.wav | NinjaSharkStudios | https://freesound.org/s/608957/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/door_close_01.ogg` | Door Open Close Heavy Wooden Hard Loud Creak Seal Theatre | LampEight | https://freesound.org/s/402465/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/door_creak_01.ogg` | Opening a creaking door | Ryding | https://freesound.org/s/125957/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/electric_crackle_01.ogg` | Long Crackle 04.wav | ironcross32 | https://freesound.org/s/582631/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/gasp_01.ogg` | breath taken aback.flac | TheCurlyOne | https://freesound.org/s/434550/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/heartbeat_loop.ogg` | Heartbeat 97 BPM | Cloud-10 | https://freesound.org/s/688735/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `sfx/helicopter_loop.ogg` | R03-02-Helicopter Flying in Place.wav | craigsmith | https://freesound.org/s/479511/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `sfx/metal_clink_01.ogg` | metal clink | waheegle | https://freesound.org/s/738634/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/paper_page_01.ogg` | Page turned | Beussa | https://freesound.org/s/749880/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/paper_page_02.ogg` | Turning page (heavy paper) | xkeril | https://freesound.org/s/856497/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/pencil_write_01.ogg` | Pencil Writing on Paper | elliotlp | https://freesound.org/s/277312/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/plastic_bag_01.ogg` | Plastic bags rustling.mp3 | Caitlin_100 | https://freesound.org/s/365520/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/radio_squelch_01.ogg` | Radio Sign Off / Squelch | JovianSounds | https://freesound.org/s/524205/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/radio_squelch_02.ogg` | Walkie-talkie end of transmission | LukaCafuka | https://freesound.org/s/760245/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/radio_static_loop.ogg` | TV Static Looping | dotY21 | https://freesound.org/s/335203/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `sfx/rifle_shot_01.ogg` | Gun Shot #1 | danlucaz | https://freesound.org/s/569847/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/rifle_shot_02.ogg` | Distant Gunshot | Resaural | https://freesound.org/s/541164/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/rockfall_01.ogg` | rockfall2a.wav | AlanCat | https://freesound.org/s/389303/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/scream_distant_01.ogg` | Grito-hombre.aif | esmayorga | https://freesound.org/s/356313/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/timber_creak_01.ogg` | Creaking Wooden Floor [2] | SoundDesignForYou | https://freesound.org/s/646688/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/timber_creak_02.ogg` | Creak 2.wav | jameswrowles | https://freesound.org/s/323555/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/tree_creak_01.ogg` | Creak 6.wav | jameswrowles | https://freesound.org/s/323559/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/tree_creak_02.ogg` | Creak 4.wav | jameswrowles | https://freesound.org/s/323560/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/tree_fall_01.ogg` | A Tree Falling Down.wav | ecfike | https://freesound.org/s/139952/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/tree_fall_02.ogg` | Big Tree Fall in Forest | Kinoton | https://freesound.org/s/494071/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/truck_engine_loop.ogg` | engine_idle_loop.wav | ReadeOnly | https://freesound.org/s/186935/ | Creative Commons 0 | faded 0.08s/0.08s, normalized to -16 LUFS, converted to ogg |
| `sfx/water_splash_01.ogg` | Water Splash in Lake 02.wav | vero.marengere | https://freesound.org/s/524512/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/wind_gust_01.ogg` | wind 8 | ZIP.Creates | https://freesound.org/s/726319/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
| `sfx/zipper_01.ogg` | Zipper Unzip 2 (Fast).wav | RutgerMuller | https://freesound.org/s/51175/ | Creative Commons 0 | silence trimmed, faded 0.003s/0.04s, normalized to -16 LUFS, converted to ogg |
