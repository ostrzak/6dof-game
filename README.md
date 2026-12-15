# Sex degrees of freedom

A Godot 4 prototype for one adult encounter in the missionary position. You play as Llem with Aia. A fixed camera shows their posture and hand placement. Aia’s dialogue responds to pace, angle, depth, and hand pressure. Controllers with rumble signal Llem’s rising arousal.

The scene clock runs for **5 minutes 24 seconds** from the start of intercourse, including time spent still. This is the 5.4-minute median from penetration to ejaculation in Waldinger and colleagues’ stopwatch study of couples in five countries. [Waldinger et al., Journal of Sexual Medicine, 2005](https://pubmed.ncbi.nlm.nih.gov/16422843/)

## Play on Windows

Extract the Windows x64 ZIP and run **Sex degrees of freedom.exe**. Build 0.4 embeds its game data in the executable. Use the D-pad and A / Cross, the arrow keys and Enter, or the mouse on the title screen.

Choose **Appearance** to set Aia’s and Llem’s skin tone, hairstyle, hair colour, and weight in two columns. Weight scales their body proportions together. Aia’s separate breast shapes also scale with weight, and Llem’s two heavier presets add abdominal fullness. **Controls** explains the stick motion and all inputs, and **Useful links** opens consent and anatomy resources. Use **Back**, B / Circle, or Esc to return to the menu. Choose **Start scene** when ready. The lesson card can take you back to the menu, and your appearance choices stay set while the game is open.

| Action | Xbox / PlayStation | Keyboard |
| --- | --- | --- |
| Start contact and move the pelvis | RT / R2 | Hold and release E |
| Move forward, back or sideways | Left stick | Arrow keys |
| Lift or lower the chest and turn | Right stick | W/S and A/D |
| Check in with Aia | A / Cross | Space |
| Say something kind | X / Square | F |
| Kiss | Y / Triangle | K |
| Ask to rejoin after slipping out | B / Circle | J |
| Cycle Llem’s right hand | LB / L1 | C |
| Squeeze with that hand | LT / L2 | Tap Q |
| Start the scene over | Hold Menu / Options | R |

### Controller check

On the Controls screen, move one input at a time and watch the live values. Both triggers should read 0 at rest and 1 when pressed fully. If the layout differs, release everything, select **Map controller**, then follow the six prompts. Move each axis fully and release it before the next prompt. Mapping applies to the selected controller for this session. A second controller’s analog input cannot take over in the middle of gameplay.

### Try the first minute

After the consent card, set a comfortable angle with the right stick and let go. Both yaw and chest elevation stay where you left them. Press RT lightly to start the clock and the opening conversation. If you held RT through a restart, release it first. Try varying RT around halfway at an easy rhythm. Holding the trigger still holds the pose. On keyboard, E gradually presses the trigger and releasing E gradually lets it out.

Use the left stick for sway or extra forward and backward travel. It returns to centre when released. With the left stick centred, the entire range of RT is safe from slips. A fast retreat near the back limit with RT almost released can break contact. Use B / Circle or J to ask to rejoin. Stillness keeps the clock running and the controls live.

Llem supports Aia’s head with his left hand. His right hand starts holding hers. LB cycles through her hand, breast and buttock. When he offers his hand again, Aia can accept or decline. Use LT for pressure in all three positions. On keyboard, tap Q to cycle through pressure levels. Aia can ask for a different pressure or withdraw from an excessive squeeze. Ease off and use LB to move on. RB is unassigned.

Press A / Cross to check in, X / Square to say something kind or Y / Triangle to kiss. Listen for changes in pace or positioning and give Aia a moment to respond after an adjustment.

The prototype saves local JSON reports in `user://encounter_reports/` when a run ends, restarts, or closes. On Windows this is `%APPDATA%\Godot\app_userdata\Sex degrees of freedom\encounter_reports`. See [TUNING.md](TUNING.md) for the movement parameters and report definitions.

The lesson puts the average erect length of 13.1 cm first. Under the review’s normal-distribution model, about 65% fall between 11.5 and 14.6 cm. The card also describes normal variation in shape, girth, and glans size and opens Laura Dodsworth’s photo feature in your browser. [Veale et al., BJU International, 2015](https://doi.org/10.1111/bju.13010) · [Manhood photo feature](https://www.theguardian.com/lifeandstyle/2017/may/27/me-and-my-penis-100-men-reveal-all)

## Open or test the project

Open `project.godot` in Godot 4 and press F5. The prototype was built with Godot 4.7.2 and the Compatibility renderer.

```sh
godot --headless --editor --path . --import
godot --headless --path . --quit-after 20
godot --headless --path . --fixed-fps 60 --script tests/gameplay.gd
godot --headless --path . --script tests/voice_playback.gd
godot --headless --path . --script tests/continuous_replay.gd
```

The gameplay suite includes 324-second steering checks at 30, 60 and 120 Hz. The voice test runs in real time for about 13 seconds. The Windows Desktop export preset uses the matching Godot Windows x64 release template.

## Voice clips

Aia’s and Llem’s English dialogue and breathing clips were generated with Gemini 3.8 Flash TTS using Sulafat and Algieba. Godot loads the bundled WAVs from `assets/voices/` and plays them locally. No API key, account or network is required to play. The bundled library contains 96 spoken recordings and 15 short vocal cues. Caption mappings live in `game/speech.gd`. The encounter schedules turns against the duration of each recording. `game/voiceover.gd` fits breaths into gaps between lines and uses the audio mix to animate the speaker’s mouth. The `aia_release.wav` clip plays with Aia’s breathing cue, with the original breath asset as a fallback.

## Licenses

Godot Engine is distributed under the MIT license. [Godot license and third-party notices](https://godotengine.org/license/)

The bundled Noto fonts are distributed under the SIL Open Font License 1.1. See `assets/NOTO-LICENSE.txt`.
