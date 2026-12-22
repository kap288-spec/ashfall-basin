# Story flags and stats

Generated from the content in `data/`. Locations are day or dialogue ids (a dialogue sets a flag when its node or choice runs).

## Stats

| Stat | Set (changed) where | Read where | Meaning |
| --- | --- | --- | --- |
| `ruth_trust` | day01_evening, day01_radio, day02_dusk +12 more | day13_report | Ruth's trust in Cal. Built by honesty and shared findings, lost by accusations. Day 13: 4+ Ruth urges full report, 2-3 asks to keep emails out, 0-1 is cold. |
| `rook_trust` | day08_rook, day10_evening, day10_rook_shaft, day12_danny | day08_rook, day12_danny, day13, day13_rook | Rook's trust. 3+ unlocks his shoulder route (rook_guides); 4+ makes him draw M-31 away on day 13. |
| `june_trust` | day01_june, day09_june, day12_june | day12_june | June's trust. 3+ at day 12 gives the blizzard shelter in her cabin. |
| `supplies` | day09_crate, day11_hollis | day11_hollis | First aid uses left (starts 3). Spent by first_aid_theo, clean_danny_wound, saving Hollis, and a Hollis blow. |

## Flags

| Flag | Set where | Read where | Meaning |
| --- | --- | --- | --- |
| `accused_ruth` | day09_evening | - | Cal accused Ruth of burying Danny (day 9). Flavor. |
| `af1_dark` | day08_den | pack.json (AF-1) | Cal knows AF-1's collar went dark the night before day 8. The Pack tab shows it. |
| `asked_caleb_trucks` | day06_caleb | - | Cal asked Caleb about night trucks. Flavor. |
| `asked_june_danny` | day01_june | - | Cal asked June about the last tech. Flavor. |
| `asked_rook_skull` | day08_rook | - | Cal asked Rook about the skull. Flavor. |
| `asked_ruth_danny` | day01_evening, day01_radio | - | Cal asked Ruth about Danny leaving. Flavor. |
| `asked_ruth_limp` | day05_evening | - | Cal asked Ruth whether Danny limped. Flavor. |
| `backed_away_right` | day04_backaway | - | Cal chose to back away calmly from M-31. Flavor. |
| `bait_pile_bear_noticed` | the game, when M-31 notices Cal (day 4) | day04 (event aware) | M-31 stood up and noticed Cal at the bait pile: Cal's "he's smelled me" beat. Set by the game, not the story data. |
| `bait_pile_bear_sprayed` | the game, when bear spray reaches M-31 (day 4) | day04, day04_pile, day04_backaway, day04_after | Cal sprayed M-31 off the bait pile: he is gone for the day, and Cal's lines and report say so. Set by the game, not the story data. |
| `bait_pile_bear_survived` | the game, when the bait pile encounter ends with Cal unhurt (day 4) | day04, day04_backaway | The bait pile encounter is over, so Cal no longer talks as if M-31 is watching. Set by the game, not the story data. |
| `bear_rules_ok` | day04_morning | - | Cal answered Ruth's bear quiz correctly. Flavor. |
| `bo_knows_truth` | day06_dawn | endings | Bo told Cal that Rook did not kill the hiker. Epilogue: Rook's name cleared. |
| `bo_late` | day13_report | day13_report, endings | Saving Hollis without June's shelter: Bo's team reaches the saddle late. Epilogue. |
| `caleb_gave_emails` | day11_caleb | day11_caleb, day13_report, endings | Caleb handed over Ridgeline's emails. Epilogue and day 13 report line. |
| `caleb_tipped_hollis` | day11_caleb | day11_hollis, endings | Caleb warned Hollis (Cal pressed or threatened him). Hollis is ready and hurts Cal. Epilogue. |
| `calmed_mara` | day06_mara_scream | - | Cal calmed Mara on the radio. Flavor. |
| `cam1_set` | day03 (strapping a camera to the flagged stake at gorge_cam_1) | day03 | Cal strapped trail camera 1 up on the lower ledge. Completes a day 3 task step. |
| `cam2_set` | day03 (strapping a camera to the flagged stake at gorge_cam_2) | day03 | Cal strapped trail camera 2 up at the log crossing. Completes a day 3 task step. |
| `cam3_set` | day03 (strapping a camera to the flagged stake at gorge_cam_3) | day03 | Cal strapped trail camera 3 up on the gravel bar. Completes a day 3 task step. |
| `chose_save_hollis` | day11_hollis | - | Cal went to Hollis after the mauling. Flavor. |
| `confronted_hollis` | day11_hollis | - | Cal answered Hollis's threat out loud. Flavor. |
| `confronted_ruth` | day09_evening | - | Cal gently confronted Ruth about the emails (day 9). Flavor. |
| `danny_hurt_slide` | day13_cornice_slide | - | No Rook route: Danny wrenched a shoulder in the cornice slide. Flavor. |
| `danny_secret_kept` | day10_danny_after | - | Cal told Danny he had not told Ruth. Flavor. |
| `danny_weak` | day13_morning | - | Night in the barn left Danny weak on day 13. Flavor. |
| `day11_resolved` | day11_hollis | day11 | Day 11's Hollis scene ended (set after the save-or-run choice). Completes a day 11 task step. |
| `defended_ruth_to_danny` | day10_danny_after | - | Cal defended Ruth to Danny. Flavor. |
| `drank_rook_tea` | day08_rook | - | Cal accepted Rook's tea. Flavor. |
| `faced_cougar` | day08_stalk | - | Cal faced the cougar. Flavor. |
| `faced_m31_alone` | day13_bear_alone | - | Cal faced M-31 without Rook. Flavor. |
| `food_bag_taken` | day01 | day01 | Cal picked up their food bag in the cabin. Completes a day 1 task step. |
| `food_stored` | day01 (the food locker) | day01, day02_night | Cal put their food bag in the locker on day 1 (set by the locker when it takes the bag). Read by the day 2 night call. |
| `froze_on_report` | day13_report | - | The day 13 report timer ran out with Cal silent (counts as go_silent). Flavor. |
| `gave_june_letter` | day12_june | - | Cal gave June Walter's letter. Flavor. |
| `gave_rook_gear` | day12_danny | - | Cal gave Rook a blanket and food. Flavor. |
| `go_silent` | day13_report | endings | Ending flag: Cal reported nothing. Suppresses report-only epilogue cards. |
| `grant_thinks_ally` | day09_grant | day11_grant | Cal feigned interest in Grant's offer. Changes Grant's day 11 call. |
| `grant_threat_active` | day11_grant | - | Cal refused Grant on day 11. Flavor. |
| `has_brother_letter` | day10_letter | - | Cal took Walter's letter. Flavor. |
| `has_danny_notebook` | day07 | day08_rook, day09_silo | Cal has Danny's notebook (day 7). Unlocks showing it to Rook (day 8) and Silo (day 9). |
| `has_mine_map` | day09_june | - | Cal has June's mine map. Flavor. |
| `heard_grant_name` | day06_caleb | - | Caleb named Grant on day 6. Flavor. |
| `hid_notebook` | day07_evening | - | Cal hid the notebook from Ruth. Flavor. |
| `hollis_dead` | day11_hollis | day11_evening, endings | Cal ran and Hollis died. Epilogue and day 11 evening call. |
| `invited_camp` | day03_hollis | - | Hollis invited Cal to camp. Flavor. |
| `jesse_fled` | day11_jesse | day11_hollis, endings | Cal pushed Jesse, so he warned Hollis and fled. Epilogue and day 11 Hollis scene. |
| `jesse_witness` | day11_jesse | day13_report, endings | Cal protected Jesse, who will testify. Epilogue and day 13 report line. |
| `june_gave_gear` | day13_morning | - | June lent snowshoes and a thermos. Flavor. |
| `june_refused` | day12_june | endings | June's trust was below 3: Cal and Danny sleep in the barn. Epilogue. |
| `june_shelter` | day12_june | day12_night, day13_morning, day13_report, endings | June's trust was 3+: shelter in her cabin. Epilogue; prevents bo_late. |
| `june_trusts` | day12_june | - | Same moment as june_shelter. Flavor. |
| `kept_danny_secret` | day10_evening | - | Cal did not tell Ruth Danny was alive (day 10). Flavor. |
| `kept_emails_secret` | day09_evening | - | Cal stayed silent about the emails. Flavor. |
| `kept_ruth_emails_out` | day13_report | - | Protect Ruth ending choice. Flavor (ending logic uses report_emails). |
| `kind_to_jesse` | day03_jesse | - | Cal was kind to Jesse on day 3. Flavor. |
| `knows_air_shaft` | day08_rook, day10_danny_after | - | Cal learned of the mine's air shaft. Flavor. |
| `knows_bait_site_2` | day11_jesse | - | Jesse revealed the second bait site. Flavor. |
| `left_hollis` | day11_hollis | - | Cal ran from Hollis. Flavor. |
| `lied_ruth_mine` | day10_morning | - | Cal hid the mine trip from Ruth. Flavor. |
| `listened_june_brother` | day09_june | - | Cal listened to June's story of Walter. Flavor. |
| `m31_wounded` | day11_hollis | day13_elk | Hollis's shot wounded M-31. Read by day 13's frozen elk scene. |
| `night_in_cold` | day12_june | day12_night, day13_morning | June refused shelter. Flavor, triggers danny_weak. |
| `pressed_caleb` | day11_caleb | - | Cal pressed Caleb without the photo. Flavor. |
| `pressed_silo` | day09_silo | - | Cal pressed Silo without the notebook. Flavor. |
| `priya_data_safe` | day11_priya | endings | Cal told Priya to copy her data off-site in time. Epilogue. |
| `promised_june` | day01_june | day09_june, day12_june | Cal promised June to stay out of the mine. Read in her day 9 and day 12 scenes (breaking it costs 1 trust). |
| `protected_jesse` | day11_jesse | - | Cal promised Jesse his name stays out of it. Flavor. |
| `pushed_kessler` | day04_evening | - | Cal urged Ruth to call Kessler. Flavor. |
| `raid_horn` | day02_raid | - | Cal used the air horn in the raid. Flavor. |
| `raid_shout` | day02_raid | - | Cal shouted in the raid. Flavor. |
| `refused_grant` | day09_grant | day11_grant | Cal refused Grant's job offer. Changes his day 11 call. |
| `report_emails` | day13_report | endings | Ending flag: Cal reports Ruth's emails. With report_hollis gives Report everything. |
| `report_hollis` | day13_report | endings | Ending flag: Cal reports Hollis and Ridgeline. Without report_emails gives Protect Ruth. |
| `rook_admitted_watcher` | day08_rook | - | Rook admitted watching Cal on day 2. Flavor. |
| `rook_guides` | day13_rook | day13 | Rook trust 3+: Rook guides along the shoulder, so the cornice does not hurt Danny. |
| `rook_offers_route` | day12_danny | - | Rook offered his route (trust 3+ on day 12). Flavor. |
| `rook_sacrificed` | day13_rook_bear | endings | Rook trust 4+: Rook drew M-31 away and did not return. Epilogue. |
| `rook_saw_notebook` | day08_rook | - | Rook saw Danny's notebook. Flavor. |
| `ruth_confessed` | day13_report | day13_report, endings | Ruth trust 4+: Ruth urges Cal to report everything. Epilogue. |
| `ruth_knows_danny` | day10_evening, day12_morning | day12_morning | Ruth knows Danny is alive. Day 12 morning call. |
| `ruth_wants_quiet` | day03_evening | - | Ruth asked Cal to keep AF-5 quiet. Flavor. |
| `saved_hollis` | day11_hollis | day11_evening, day12_morning, day13_report, endings | Cal saved Hollis (gets recorded confession, costs time). Epilogue, day 12 call, day 13 report. |
| `saw_bait_pile` | day04_pile | - | Cal saw the bait pile. Flavor. |
| `saw_night_figure` | day05_cards | - | Cal saw the night figure photo. Flavor. |
| `saw_watcher` | day02_watcher | day02 | Cal saw the bearded watcher on day 2. Triggers Ruth's dusk call. |
| `screen_door_torn` | the night-2 black bear raid (WorldEvents) | the game (WorldBuilder) | The bear tore the research cabin's screen door off; it lies in the grass west of the porch from then on (always from day 3). Set by the game, not the story data. |
| `sent_kessler_photos` | day05_kessler | - | Cal promised Kessler photos. Flavor. |
| `silo_confessed` | day09_silo | day13_report, endings | Silo confessed after seeing Danny's notebook. Epilogue and day 13 report line. |
| `solved_bait` | clues:bait_maker | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_danny` | clues:danny_quit | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_den` | clues:den_secret | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_figure` | clues:night_figure | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_fixer` | clues:fixer | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_flight` | clues:flight_log | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_killer` | clues:who_killing | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_pack` | clues:pack | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_person` | clues:person_or_bear | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_ruth` | clues:ruth_knew | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_scat` | clues:scat | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_skull` | clues:skull | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `solved_theo` | clues:theo_bear | - | Notebook question solved. Flavor (unlocks nothing yet). |
| `stayed_after_theo` | day06_evening | - | Cal chose to stay after Theo's mauling. Flavor. |
| `suspected_hollis_early` | day04_evening | - | Cal voiced suspicion of Hollis on day 4. Flavor. |
| `threatened_caleb` | day11_caleb | - | Cal threatened Caleb. Flavor. |
| `threatened_jesse` | day11_jesse | - | Cal threatened Jesse. Flavor. |
| `told_hollis_cams` | day03_hollis | - | Cal told Hollis exactly where cameras went. Flavor. |
| `told_june_truth` | day09_june | - | Cal told June about the dead wolves. Flavor. |
| `told_ruth_danny` | day10_evening | day12_morning | Cal told Ruth Danny is alive (day 10). Gains Ruth trust, loses Rook trust. |
| `told_ruth_mine` | day10_morning | - | Cal told Ruth about the mine trip. Flavor. |
| `told_ruth_notebook` | day07_evening | - | Cal told Ruth about the notebook. Flavor. |
| `told_ruth_rook` | day08_evening | - | Cal told Ruth about Rook. Flavor. |
| `told_ruth_watcher` | day02_dusk | - | Cal told Ruth about the watcher. Flavor. |
| `warned_theo` | day05_theomara | - | Cal warned Theo to hang his food. Flavor. |
