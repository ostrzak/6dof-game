# Sex degrees of freedom

A Godot 4 prototype for one adult encounter in the missionary position. You play as Llem with Aia. A fixed camera shows their posture and hand placement. Aia’s dialogue responds to pace, angle, depth, and hand pressure. Controllers with rumble signal Llem’s rising arousal.

The scene clock runs for **5 minutes 24 seconds** from the start of intercourse, including pauses. This is the 5.4-minute median from penetration to ejaculation in Waldinger and colleagues’ stopwatch study of couples in five countries. [Waldinger et al., Journal of Sexual Medicine, 2005](https://pubmed.ncbi.nlm.nih.gov/16422843/)

## Play on Windows

Extract the Windows x64 ZIP and run **Sex degrees of freedom.exe**. Keep **Sex degrees of freedom.pck** in the same folder. Use the D-pad and A / Cross, the arrow keys and Enter, or the mouse on the title screen.

Choose **Appearance** to set Aia’s and Llem’s skin tone, hairstyle, hair colour, and weight in two columns. Weight scales their body proportions together. Aia’s separate breast shapes also scale with weight, and Llem’s two heavier presets add abdominal fullness. **Controls** explains the stick motion and all inputs, and **Useful links** opens consent and anatomy resources. Use **Back**, B / Circle, or Esc to return to the menu. Choose **Start scene** when ready. The lesson card can take you back to the menu, and your appearance choices stay set while the game is open.

| Action | Xbox / PlayStation | Keyboard |
| --- | --- | --- |
| Lift or lower and turn | Left stick | W/S and A/D |
| Change depth and shift sideways in the turned plane | Right stick | Arrow keys |
| Check in or invite Aia to continue | A / Cross | Space |
| Say something kind | X / Square | F |
| Kiss | Y / Triangle | K |
| Ask to rejoin after slipping out | B / Circle | J |
| Cycle the left or right hand placement | LB or RB / L1 or R1 | Z or C |
| Change left or right hand pressure | LT or RT / L2 or R2 | Tap Q or E |
| Start the scene over | Hold Menu / Options | R |

Sweep a stick away from center to move. A quicker sweep moves faster. A centered or stationary stick settles the movement with a short coast. Sweep in the opposite direction to reverse course.

Each hand cycles through a brace near the shoulder, a wider brace, and an offered palm. Aia starts each run with one of three combinations of touches on Llem’s forearms and upper arms. She withdraws during pauses and moves her hand to an accepted hand hold. She can decline an offer, ask for more room, ask for a firmer or gentler grip on either side, or release a grip that gets too firm. On keyboard, tapping the same key cycles that hand’s pressure from light to firm and back to release.

The consent card establishes that Aia and Llem have agreed to the encounter and to kissing. After you move, about four seconds of still sticks pauses contact. The opening gives you eight seconds to get oriented. Aia also asks for a breath around 14 seconds. Use A / Cross or Space to invite her to continue after a pause and wait for her answer. Y / Triangle starts the kiss animation during active contact. The distinct breath cue can play when the pace, depth, angle, and placement suit Aia after resuming.

A fast pullback at the outer end of travel can make Llem slip out when he’s close to climax. Press B / Circle or J to ask to rejoin. After Aia agrees, Llem moves back into alignment and the sticks regain control. Aia can also ask to go a little faster or acknowledge a correction with “That feels better.”

The prototype saves local JSON reports in `user://encounter_reports/` when a run ends, restarts, or closes. On Windows this is `%APPDATA%\Godot\app_userdata\Sex degrees of freedom\encounter_reports`. See [TUNING.md](TUNING.md) for the movement parameters and report definitions.

The lesson puts the average erect length of 13.1 cm first. Under the review’s normal-distribution model, about 65% fall between 11.5 and 14.6 cm. The card also describes normal variation in shape, girth, and glans size and opens Laura Dodsworth’s photo feature in your browser. [Veale et al., BJU International, 2015](https://doi.org/10.1111/bju.13010) · [Manhood photo feature](https://www.theguardian.com/lifeandstyle/2017/may/27/me-and-my-penis-100-men-reveal-all)

## Open or test the project

Open `project.godot` in Godot 4 and press F5. The prototype was built with Godot 4.7.2 and the Compatibility renderer.

```sh
godot --headless --editor --path . --import
godot --headless --path . --quit-after 20
godot --headless --path . --script tests/gameplay.gd
```

The Windows Desktop export preset uses the matching Godot Windows x64 release template.

## Voice clips

Aia’s and Llem’s English dialogue and breathing clips were generated with Gemini 3.8 Flash TTS using Sulafat and Algieba. Godot loads the bundled WAVs from `assets/voices/` and plays them locally. The caption-to-file mapping is in `game/voiceover.gd`. The `aia_release.wav` clip plays with Aia’s breathing cue, with the original breath asset as a fallback.

## Licenses

Godot Engine is distributed under the MIT license. [Godot license and third-party notices](https://godotengine.org/license/)

The bundled Noto fonts are distributed under the SIL Open Font License 1.1. See `assets/NOTO-LICENSE.txt`.
