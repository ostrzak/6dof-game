# Encounter tuning

The scene clock runs for 324 seconds after the first deliberate RT press at 12% or more. This uses the 5.4-minute median in [Waldinger et al., 2005](https://pubmed.ncbi.nlm.nih.gov/16422843/). It is a fixed prototype duration. All steering, feedback, and character preferences below are game design choices. They are specific to these fictional characters.

## Steering

The left stick sets absolute position with a 12% per-axis deadzone. Its travel is ±0.16 sideways and ±0.12 forward/back. On release the body returns to its fixed origin. RT controls the pelvic arc over ±0.34 radians. Both use a smoothing fraction of `1 − exp(−27.1 × dt)`, reaching 90% in about 85 ms. Keyboard E changes trigger travel at 2.4 per second.

The right stick sets angular rates with a 15% deadzone. Yaw changes at up to 48°/s within ±25°. Chest inclination starts at 24° and changes at up to 35°/s within 8–42°. Release holds both values. The renderer constrains shoulders to keep hands within reach. Yaw rotates the local displacement once for display. It cannot change depth or generate outward speed.

## Movement and preferences

- Depth is `clamp(0.22 + 0.56 × filtered_RT − 0.22 × filtered_back, 0, 1)`. Desired depth eases from 0.53 to 0.46 and desired yaw from +0.10 to −0.08 radians between 25 and 40 seconds of motion. Only the preferences change. The player’s position and limits remain fixed.
- Raw pace is local translation speed, divided by 0.48 and capped at 1. An exponential moving average with a 0.18-second time constant smooths reversals. Pace above 0.04 counts as moving. A second average of pace over 0.66 seconds measures the established rhythm. Spoken depth guidance follows depth with a 0.58-second time constant.
- Depth fit is `1 − smoothstep(0.14, 0.38, absolute depth error)`. Yaw fit is `1 − smoothstep(0.18, 0.49, absolute yaw error in radians)`. Alignment fit is the smaller value.
- Relaxed movement requires pace 0.12–0.72, fit above 0.63, and comfortable right-hand pressure. This allows about 0.239 depth error and 0.308 rad (17.6°) yaw error. Comfort follows a 0.90 target under these conditions. Otherwise it tends toward 0.70 to 0.21 depending on pace. Poor alignment and grip can further cap it. The model adjusts comfort by up to 0.52 per second.
- Aia leans closer, follows fore/aft movement with a short delay, moves her hand along an arm, softens her eyes and nods on positive responses. She shifts back and looks away when strained. Her responses build over several frames, before the threshold for a spoken request.
- LT drives right-hand pressure at up to 3.6 units per second. A resting hand needs no squeeze. With pressure applied, 0.31–0.65 is comfortable. At 0.86 Aia withdraws. When LB returns to hand holding, Aia considers the offer after the spoken question with a comfort floor of 0.51 and pressure at or below 0.65.
- The distinct breath cue can play once at elapsed time 28 seconds or later. It requires six accumulated seconds of relaxed movement, current positive movement, and a quiet opening in the conversation. Each second outside the relaxed range spends 0.38 seconds of that credit.

## Dialogue and timing

- A check-in samples conditions when Aia answers. Llem’s question waits for any ongoing line to finish. Aia answers 0.21–0.38 seconds after the recorded question ends. Expressions follow the current speaker. Speech takes priority over breaths. Slipping and the end of the scene interrupt the conversation.
- Comfortable movement can prompt a short encouraging line after the opening, with later spontaneous reactions spaced 14–23 seconds apart. A kiss can elicit a response after the animation. Check-ins, kind words, feedback and confirmations each cycle through context-specific lines.
- Aia can ask for a change after the first 13 seconds of movement and every 83 moving seconds thereafter, once the rhythm has settled. With rhythm at or above 0.32 she asks for 15% less speed. Otherwise she asks for 17% more. These requests last up to 17 seconds and never modify the controls.
- Depth advice starts above +0.16 or below −0.19 from target. Turn advice starts above 0.21 rad (12°) of yaw error. Aia can ask to slow down above 0.72 rhythm or speed up after 1.35 seconds with pace above 0.04 and below 0.12. She can volunteer guidance after about 1.28 seconds of strain. Recurring misses can also prompt advice after a long quiet stretch. Repeated reminders generally wait at least 14 seconds.
- A correction requires 0.75 seconds continuously in the requested range. Both position axes must settle before a spoken alignment confirmation. A sustained miss of 1.2 seconds can also lead to this confirmation, with a 6.5-second cooldown. Feedback can resolve while Aia is speaking. A later line acknowledges the adjustment if it still fits.
- Stillness keeps the scene active. Aia can make one quiet remark after six seconds of stillness following movement. There is no timed break.

## Rumble and loss of contact

Llem’s arousal starts at 0.10. Above 0.16 pace it changes by `0.0117 × pace − 0.00185` per second, capped at 0.76. Stillness recovers 0.00370 per second and loss of contact recovers 0.00850 per second. Reaching 0.56 enables the final 45-second ramp. Controller rumble begins above 0.33 during active contact.

A slip requires RT below 8%, backward input and filtered backward position above 82%, depth at or below 4% and outward speed of at least 0.32. Speed is the measured reduction in depth per second multiplied by 0.45. Detection rearms above 15% depth. Arousal does not affect it. B / Circle or J asks to rejoin. After a spoken agreement Llem resumes at Aia’s preferred yaw with depth controlled by the live inputs.

## Local encounter reports

Finished, restarted, and closed runs write JSON files in `user://encounter_reports/`. Schema version 3 adds filtered body position, trigger travel, inclination and withdrawal to the sample columns. The legacy left grip stays zero. `steering` is `trigger`.

- **Samples** appear roughly every 0.10 seconds. `sample_columns` names each field. Position is in world coordinates, while depth comes from local travel. Samples include pose, pace, targets, alignment, comfort, grips, joined hands, placements and movement input.
- **Events** include dialogue with the established rhythm and any relative pace goal, check-ins, kind words, kisses, hand-placement changes, responses to advice, alignment confirmations and slips. A slip records the trigger pose, local outward speed and arousal. Rejoin events include time apart.
- **Summary** includes active and moving time, comfortable movement time and fraction, mean active depth and yaw errors, travel, time outside the pace range, grip issues, disengagements, time apart, rejoin agreements and response latency. The legacy paused fields only count time apart after a slip.
- The encounter supplies the same correction outcome to the report and to the feedback logic. Latency includes the hold time. A new request may supersede an earlier one, a withdrawn offer can cancel hand advice and an optional rhythm change can expire. Repeated copies of an open request share its response timer.
