# Encounter tuning

The scene runs for 324 seconds of elapsed time after Begin scene, including pauses. The measurement used for that clock is the 5.4-minute median from penetration to ejaculation in the five-country stopwatch study. [Waldinger et al., 2005](https://pubmed.ncbi.nlm.nih.gov/16422843/)

## Movement and fit

The pose is the missionary position. Aia’s target switches when she agrees to resume after her scheduled pause. Her resting hand-placement pattern is randomized when the scene starts over.

| Parameter | Opening | After Aia agrees to resume |
| --- | ---: | ---: |
| Preferred depth on a 0–1 scale | 0.53 | 0.43 |
| Preferred yaw relative to centre | +0.10 rad (+5.7°) | −0.08 rad (−4.6°) |

- Depth is `clamp(0.5 − yaw-local fore/aft offset / 0.52, 0, 1)`. The rig limits yaw to ±π/7, or about ±25.7°.
- Raw pace is translation speed plus 0.035 model units per radian of yaw change, divided by 0.48 and capped at 1. The model tracks that value at 2.8 pace units per second. Lift and lateral movement contribute to translation speed.
- Depth fit is `1 − smoothstep(0.14, 0.38, absolute depth error)`. Yaw fit is `1 − smoothstep(0.18, 0.49, absolute yaw error in radians)`. Alignment fit is the smaller of those scores.
- Relaxed movement requires pace from 0.12 through 0.72, alignment fit above 0.63, comfortable pressure on any joined hands, and space for Aia’s right shoulder after her pause. That alignment cutoff allows about 0.239 depth error and 0.308 rad (17.6°) of yaw error. Aia’s animated breathing runs independently of the movement judge.
- Aia’s comfort moves toward 0.90 with relaxed movement. Otherwise its target falls from 0.70 to 0.21 as pace rises through 0.72–1.00. Alignment caps that target from 0.27 to 0.96, and grip or shoulder-space issues cap it at 0.64. Active comfort moves at 0.52 per second. While resting it moves toward 0.54 at 0.65 per second.
- The breath cue can play once after Aia has agreed to resume, at elapsed time 28 seconds or later. A run needs six accumulated seconds of relaxed movement. An out-of-range second spends 0.38 seconds of that credit. A pause resets it.
- Aia requests a pause at 14 seconds and gives herself at least 2.8 seconds to settle. Still-stick pauses use eight seconds of grace at the opening and four seconds after you move or resume. She answers a new invitation after 1.10 seconds.
- Depth advice starts above +0.16 or below −0.19 from target. Turn advice starts above 0.21 rad (12°) of yaw error. Slow-down advice starts above 0.72 pace. Proactive advice follows about 1.28 seconds of strain once its cooldown permits. Strain rises for pace above 0.78, fit below 0.54, unsuitable grip pressure, or the right shoulder needing space.
- Aia can ask for a faster pace while aligned and moving above 0.04 but below 0.12 pace. She volunteers the request after 1.35 continuous seconds at that pace once her dialogue cooldown permits. A correct response stays within 0.12–0.72.
- “That feels better” follows 0.75 seconds continuously inside both the depth and yaw feedback ranges after an alignment request or at least 1.2 seconds outside either range. Aia waits for room to speak and allows at least 6.5 seconds between acknowledgements.
- Contact is lost after 0.28 continuous seconds at depth 0.075 or less, or outside the contact limits. The limits use the squared sum of yaw-local sideways displacement divided by 0.19, upward lift divided by 0.125, and yaw error divided by 0.49 rad. A sum of 1 or higher is outside. A return inside resets the timer.
- B / Circle or J sends a rejoin invitation after contact is lost. After Aia agrees, Llem returns to her current depth and yaw targets. The reply waits at least 1.10 seconds and respects her longer breathing break if it is in progress. The scene clock keeps running throughout.
- Joined left-hand grip is comfortable from 0.22 to 0.55 and joined right-hand grip from 0.31 to 0.65. Aia releases at 0.76 left or 0.86 right. She considers hand offers after 0.86 seconds, with a comfort floor of 0.51 and pressure at or below the upper limit.
- Llem’s arousal starts at 0.10. Above 0.16 pace it changes by `0.0117 × pace − 0.00185` per second, with pace-driven arousal capped at 0.76. Stillness recovers 0.00370 per second and rest recovers 0.00850 per second. Reaching 0.56 enables the final 45-second ramp. Controller rumble begins above 0.33 arousal during active contact.

## Local encounter reports

Each finished, restarted, or closed run writes a JSON file in `user://encounter_reports/`. The schema is identified by `schema_version`. The report starts with the encounter clock, after the consent card.

- **Samples** come roughly every 0.10 seconds. `sample_columns` names the fields for each row, including pose, yaw, depth, pace, targets, alignment, comfort, grip, joined hands, placements, and movement input.
- **Events** include dialogue, phase transitions, check-ins, resume invitations, kind words, kisses, hand-placement changes, responses to actionable advice, alignment acknowledgements, and disengagements with their cause and pose. Rejoin events include the time since disengaging.
- **Summary** includes active and paused time, comfortable movement time and its fraction of moving time, motion input while paused, mean active depth and yaw errors, movement distance, time below or above the pace range, time with unsuitable grip or right-hand placement, disengagements and time apart, resumption and rejoin agreements, and alignment acknowledgements. Schema version 2 keeps the original sample columns.
- A request counts as resolved after 0.75 seconds continuously inside that request’s acceptable range during active contact. Response latency includes that hold time. A new request can supersede an earlier one. Repeated copies of an open request share its response timer.
- Report measures describe observable responses to Aia. Check-ins, comfort, and response latency are available as independent quantities.
