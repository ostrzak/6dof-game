# Sex degrees of freedom

A Godot 4 prototype for one adult encounter in the missionary position. You play as Llem with Aia. A fixed camera shows their posture and hand placement. Aia’s dialogue responds to pace, angle, depth, and hand pressure. Controllers with rumble signal Llem’s rising arousal.

The scene clock runs for **5 minutes 24 seconds** from the start of intercourse, including time spent still. This is the 5.4-minute median from penetration to ejaculation in Waldinger and colleagues’ stopwatch study of couples in five countries. [Waldinger et al., Journal of Sexual Medicine, 2005](https://pubmed.ncbi.nlm.nih.gov/16422843/)

## Play on Windows

Extract the Windows x64 ZIP and run **Sex degrees of freedom.exe**. Keep **Sex degrees of freedom.pck** in the same folder. Use the D-pad and A / Cross, the arrow keys and Enter, or the mouse on the title screen.

Choose **Appearance** to set Aia’s and Llem’s skin tone, hairstyle, hair colour, and weight in two columns. Weight scales their body proportions together. Aia’s separate breast shapes also scale with weight, and Llem’s two heavier presets add abdominal fullness. **Controls** explains the stick motion and all inputs, and **Useful links** opens consent and anatomy resources. Use **Back**, B / Circle, or Esc to return to the menu. Choose **Start scene** when ready. The lesson card can take you back to the menu, and your appearance choices stay set while the game is open.

| Action | Xbox / PlayStation | Keyboard |
| --- | --- | --- |
| Lift or lower and turn | Left stick | W/S and A/D |
| Change depth and shift sideways in the turned plane | Right stick | Arrow keys |
| Check in with Aia | A / Cross | Space |
| Say something kind | X / Square | F |
| Kiss | Y / Triangle | K |
| Ask to rejoin after slipping out | B / Circle | J |
| Cycle the left or right hand placement | LB or RB / L1 or R1 | Z or C |
| Change left or right hand pressure | LT or RT / L2 or R2 | Tap Q or E |
| Start the scene over | Hold Menu / Options | R |

### Try the first minute

Start with the right stick. Rock it about halfway up and down, moving through the centre at an easy pace. Use small taps of the left stick to turn. Aia leans in, softens her gaze, and follows a comfortable rhythm. When she turns away or shifts a shoulder, listen for a request or press **A / Cross** to check in. After a change, give her a moment to respond.

**Tilt to move** is the default. A slight tilt moves slowly, holding it maintains motion, and releasing it settles the pose. Try a smaller tilt when Aia asks to slow down. **Controls → Sweep to move** restores the original gesture. A faster outward sweep moves faster. A stationary stick settles the movement even if it stays deflected. Both modes use the same local axes and travel limits. Changing yaw leaves depth and lateral position intact in that frame.

The opening card establishes that both adults have agreed to this encounter and to kissing. Letting go leaves the controls live. The clock keeps running. There is no timed interruption and no button to resume from stillness. Aia can ask for more or less speed based on the rhythm you established. She may also ask for more room at her right shoulder. Tap **RB / R1 / C** once from the starting position to move that hand wider.

Each hand cycles through a brace near the shoulder, a wider brace, and an offered palm. Aia starts in one of three combinations of touches on Llem’s forearms and upper arms. She can accept a hand, decline an offer, ask for a firmer or gentler grip, or release a grip that gets too firm. On keyboard, tap the corresponding key to cycle from light pressure to firm and back to release.

Only a fast pullback at the outer end of travel near the end of a high-arousal run can cause a slip. Press **B / Circle / J** to ask to rejoin after an actual slip. Aia’s agreement restores contact at her current alignment. **Y / Triangle / K** kisses directly during active contact.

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

The gameplay suite includes a 324-second replay in each steering mode. The voice test runs in real time for about 13 seconds. The Windows Desktop export preset uses the matching Godot Windows x64 release template.

## Voice clips

Aia’s and Llem’s English dialogue and breathing clips were generated with Gemini 3.8 Flash TTS using Sulafat and Algieba. Godot loads the bundled WAVs from `assets/voices/` and plays them locally. No API key, account or network is required to play. The active library contains 96 spoken recordings and 15 short vocal cues. Caption mappings live in `game/speech.gd`. The encounter schedules turns against the duration of each recording. `game/voiceover.gd` fits breaths into gaps between lines and uses the audio mix to animate the speaker’s mouth. The `aia_release.wav` clip plays with Aia’s breathing cue, with the original breath asset as a fallback.

## Licenses

Godot Engine is distributed under the MIT license. [Godot license and third-party notices](https://godotengine.org/license/)

The bundled Noto fonts are distributed under the SIL Open Font License 1.1. See `assets/NOTO-LICENSE.txt`.
