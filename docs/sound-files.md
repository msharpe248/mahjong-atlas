# Sound files

The brief the sound effects were made to, and where each one is used. Keep this up to date so
any file can be remade, or a new one commissioned, without reverse-engineering the code.

## Where they live and how they are found

- The recordings are in `MahjongKit/Sources/MahjongUI/Resources/Sounds/` and ship inside the
  MahjongUI package's resource bundle. They are bundled as delivered: nothing is converted.
- `SoundPlayer` (`MahjongKit/Sources/MahjongUI/Sound.swift`) looks each effect up by file name.
  For variations it loads `name_1.wav`, `name_2.wav` and so on, up to `name_9.wav`, stopping at
  the first number that is missing; with no numbered files it loads `name.wav`.
- **To replace a sound**, overwrite the file, keeping its name. **To add a variation**, add the
  next number (`tile_discard_5.wav`). No code changes are needed for either.
- A sound whose file is missing falls back to a simple synthesised stand-in (tile clacks and a
  chime) where one exists, and is silent otherwise. Nothing breaks if a file is removed.
- `GameSession.swift` decides when each effect plays. Relative loudness is set per effect in
  `SoundPlayer.Effect.gain`, so a remade file does not need to match the old one's level exactly.

## Format

- **File type**: WAV, 16-bit PCM (24-bit is fine), 44.1 kHz. Other sample rates are converted
  when the file is loaded, but 44.1 kHz avoids the conversion.
- **Channels**: mono for tile sounds; stereo is fine for the shuffle and the win and match
  jingles. Mono files play equally from both sides.
- **Level**: peaks around −3 dBFS, with the tile sounds matched to each other in loudness.
- **Trim**: the sound should start within about 10 ms of the file start and fade to silence at
  the end.
- **Character**: fairly dry, with little reverb, since several can overlap.
- **Rights**: cleared for commercial App Store distribution, ideally without an attribution
  requirement.
- **Naming**: lowercase with underscores, exactly as listed, with a `.wav` extension
  (for example `tile_discard_1.wav`).

## The files

All 22 were delivered on 30 November 2026 (`mahjong-sound-effects.zip`) and are in use. The
"Delivered" column is what arrived, as a reference for a remake.

### Tiles and melds

| File | Brief | Delivered | When it plays |
| --- | --- | --- | --- |
| `tile_draw_1` … `tile_draw_3` | 0.1–0.2 s | 0.14–0.18 s, mono | You draw from the wall: a tile picked up and set on the rack. Opponents' draws are silent. One of the three is picked at random, never the same one twice running. |
| `tile_discard_1` … `tile_discard_4` | 0.15–0.3 s | 0.16–0.22 s, mono | Any player discards: a tile clacked face-up onto the table. By far the most frequent sound, so the variations matter most here. Picked at random like the draws. |
| `meld_expose` | 0.3–0.5 s | 0.34 s, mono | Someone claims a discard for a chow or pung, or makes an American exposure of three: several tiles set down together. |
| `kong_declare` | 0.4–0.7 s | 0.45 s, mono | A kong: claimed from a discard, declared from the hand, or added to an exposed pung. Heavier than `meld_expose`. |
| `flower_reveal` | 0.3–0.6 s | 0.40 s, mono | A flower or season is set aside and replaced during play (Chinese rules), by any player. |
| `joker_swap` | 0.3–0.5 s | 0.30 s, mono | American joker exchange: two quick tile clicks. |
| `charleston_pass` | 0.3–0.6 s | 0.45 s, mono | Each Charleston pass: tiles slid across the felt. |
| `shuffle_deal` | 2–4 s | 3.18 s, stereo | Start of each hand: tiles being washed and dealt. Play carries on underneath it. |

### Your own hand

| File | Brief | Delivered | When it plays |
| --- | --- | --- | --- |
| `tile_select` | under 0.1 s | 0.08 s, mono | Raising or lowering a tile in your hand, and picking tiles for a Charleston pass: a soft tick. |
| `tile_slide` | 0.1–0.2 s | 0.16 s, mono | Rearranging a tile in your rack, or sorting the hand. |
| `claim_prompt` | 0.2–0.4 s | 0.24 s, mono | You are offered a discard (chow, pung, kong or mahjong): a soft cue that a decision is waiting, a quarter of a second after the discard lands. Not played in advanced play, where noticing the chance is the player's job. |
| `hand_ready` | 0.3–0.6 s | 0.45 s, mono | Your hand comes within one tile of mahjong. It is the audible half of the "closest hands" strip, so it is not played when that helper is switched off. It plays again only if the hand stops being ready and becomes ready again. |

### End of a hand and of the match

| File | Brief | Delivered | When it plays |
| --- | --- | --- | --- |
| `win` | 1.5–3 s | 2.24 s, stereo | You declare mahjong. |
| `win_opponent` | 1–2 s | 1.64 s, stereo | An opponent declares mahjong. |
| `wall_game` | 1–2 s | 1.41 s, mono | The wall runs out with no winner: neutral, slightly deflating. |
| `match_win` | 2–4 s | 3.22 s, stereo | The last hand of the match has ended and you finished first. Starts just after the sound that ended the hand (`win`, `win_opponent` or `wall_game`) has finished. |
| `match_lose` | 2–4 s | 2.59 s, stereo | As `match_win`, when an opponent finished first. |

## Not made yet: spoken calls

Optional. Nothing in the app plays these today; they would need wiring in.

| File | When it would play |
| --- | --- |
| `call_chow` | The claiming player calls a chow in Chinese play ("Chi", or the English word). |
| `call_pung` | The claiming player calls a pung ("Peng", or the English word). |
| `call_kong` | The claiming player calls a kong ("Gang", or the English word). |
| `call_mahjong` | The winner's call ("Hu" or "Mahjong!"). |
| `call_flower` | Declaring a flower. |

One voice needs five files; a distinct voice for each of the three opponents triples that.
Naming every discard aloud, as American players do, would be about 40 files per voice, so that is
best left for later.

## Provenance

- **Source**: all 22 files were generated with ChatGPT (OpenAI) by the project owner and
  delivered on 30 November 2026 as a ZIP containing only the WAVs. To have one remade, the
  brief is that file's row in the tables above together with the Format section.
- **Licence**: ChatGPT's own statement when it delivered the files, as passed on by the
  project owner:

  > The ZIP contains only the 22 WAVs. I synthesized them from scratch, so there are no
  > third-party sample licenses, royalties, or credits to include in your app.
  >
  > You can bundle the sounds in your commercial Mahjong app. To the extent permitted by law,
  > OpenAI assigns any rights it has in the output to you or, if you used an organization
  > account, to the customer organization. OpenAI Terms of Use · OpenAI Services Agreement

  So the app carries no attribution or third-party licence for the sounds. The terms it
  cites are OpenAI's Terms of Use and Services Agreement, which are worth a glance at
  submission time in case they have changed.
