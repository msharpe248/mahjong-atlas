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
- The spoken calls are looked up by call and voice: `call_pung_female.wav`, `call_pung_male.wav`.
  Everything in the package's resources ends up in one folder, so two files cannot share a name:
  a delivery laid out as `voices/female/call_pung.wav` is renamed on the way in.
- A sound whose file is missing falls back to a simple synthesised stand-in (tile clacks and a
  chime) where one exists, and is silent otherwise. A spoken call whose file is missing is not
  said. Nothing breaks if a file is removed.
- `GameSession.swift` decides when each effect plays. Relative loudness is set per effect in
  `SoundPlayer.Effect.gain`, and per voice in `SoundPlayer.Voice.gain`, so a remade file does
  not need to match the old one's level exactly.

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

The 22 effects were delivered on 30 November 2026 (`mahjong-sound-effects.zip`) and are in use.
Two of them, `shuffle_deal` and `tile_slide`, were replaced on 2 December 2026
(`mahjong-sound-updates.zip`), which also brought the ten spoken calls, and replaced again later
the same day with a pair edited from a real recording of a mahjong game (see Provenance). The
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
| `shuffle_deal` | 2–4 s | 3.30 s, stereo (third version, from a recording of real tiles; the first was 3.18 s and the second 3.50 s, both generated) | Start of each hand: tiles being washed and dealt. Play carries on underneath it. |

### Your own hand

| File | Brief | Delivered | When it plays |
| --- | --- | --- | --- |
| `tile_select` | under 0.1 s | 0.08 s, mono | Raising or lowering a tile in your hand, and picking tiles for a Charleston pass: a soft tick. |
| `tile_slide` | 0.1–0.2 s | 0.18 s, mono (third version, from the same recording as the shuffle) | Rearranging a tile in your rack, or sorting the hand. |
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

## Spoken calls

One word, said by the player who makes the call, on top of the tile sound for it. There are
two voices, a woman's and a man's, and five words in each: ten files.

| File | Delivered (female / male) | When it is said |
| --- | --- | --- |
| `call_chow_female`, `call_chow_male` | 0.47 s / 0.53 s, mono | A player claims a discard for a chow. |
| `call_pung_female`, `call_pung_male` | 0.54 s / 0.52 s, mono | A player claims a discard for a pung, or makes an American exposure of three. |
| `call_kong_female`, `call_kong_male` | 0.51 s / 0.54 s, mono | A kong: claimed from a discard, declared from the hand, or added to an exposed pung. |
| `call_mahjong_female`, `call_mahjong_male` | 0.60 s / 0.73 s, mono | A player goes out. It sounds together with `win` or `win_opponent`. |
| `call_flower_female`, `call_flower_male` | 0.58 s / 0.68 s, mono | A flower or season is set aside and replaced during play. Flowers set aside at the deal are not announced. |

- **Brief for a remake**: one word, 0.4–0.8 s, mono, said as a player would at the table:
  clear and unhurried, not shouted. The Format section applies, except that speech is much
  denser than a tile clack: these arrived peaking at −3 dBFS like the effects but about 6 to
  8 dB louder on average, and the woman's voice about 2 dB louder than the man's. The gains
  in `SoundPlayer.Voice.gain` allow for both.
- **The words** are taken to be the English ones on the table's banners: Chow, Pung, Kong,
  Mahjong, Flower. The same recordings are used in every rule set, as the banners are. An
  American exposure of five or six has no word recorded and is not announced.
- **Who has which voice** is a setting (Settings, Voices): each of the four players can have
  the woman's voice, the man's, or none. To begin with the three other players have the voices
  that suit the names they start out with (Mei and Sofia the woman's, Arthur the man's) and the
  player's own calls are silent. The voice belongs to the seat, so it stays put if a player is
  renamed in New Game. Spoken calls can be switched off altogether there, and are off whenever
  sound effects are.
- **One player's calls follow one another** and do not overlap: a kong and the flower drawn to
  replace its tile happen at the same moment, and are said one after the other. A call that
  would have to wait more than a second and a half is dropped. Different players can speak at
  the same time.
- **Not made**: a distinct voice for each opponent (two of the three share the woman's voice);
  the words some rule sets use instead (riichi's pon, chii, kan, ron and tsumo, for example);
  and naming every discard aloud, as American players do, which would be about 40 files a
  voice.

## Provenance

- **The shuffle and the tile slide in use now** (`shuffle_deal`, `tile_slide`) are the only two
  files made from someone else's recording; the rest were generated. The project owner had ten pairs made on 2 December 2026
  (`mahjong-10-sound-options`) and chose option 04, "Macao wash and settle": "Connected Mahjong
  wash with a quieter, natural settle." The listening guide delivered with the options says
  both files of that pair were made from one source recording, released under CC0 1.0:

  > macao: Playing Mahjong at Apartment, al.barbosa
  > https://freesound.org/people/al.barbosa/sounds/149041/

  Checked on 2 December 2026: that Freesound page gives the licence as Creative Commons 0
  (https://creativecommons.org/publicdomain/zero/1.0/), which allows copying, changing and
  commercial use without permission or credit. What has not been checked is the guide's own
  account, that these two files come from that recording and nothing else. The two generated
  versions they replaced are in the repository's history (commit `d864c02`, and the first
  delivery before it). A pair tried in between (`mahjong-stone-clack-updates.zip`) was not kept.
- **Second delivery, 2 December 2026**: `mahjong-sound-updates.zip` held the two replacement
  effects and the ten spoken calls. The project owner made them in the same place as the
  first delivery: generated with ChatGPT (OpenAI). The statement quoted below was given with
  the first 22 files; no separate one was passed on with these twelve.
- **Source of the first delivery**: all 22 files were generated with ChatGPT (OpenAI) by the
  project owner and delivered on 30 November 2026 as a ZIP containing only the WAVs. To have
  one remade, the brief is that file's row in the tables above together with the Format
  section.
- **Licence**: ChatGPT's own statement when it delivered the files, as passed on by the
  project owner:

  > The ZIP contains only the 22 WAVs. I synthesized them from scratch, so there are no
  > third-party sample licenses, royalties, or credits to include in your app.
  >
  > You can bundle the sounds in your commercial Mahjong app. To the extent permitted by law,
  > OpenAI assigns any rights it has in the output to you or, if you used an organization
  > account, to the customer organization. OpenAI Terms of Use · OpenAI Services Agreement

  So the app carries no attribution or third-party licence for the sounds. That statement
  covers the generated files only; the shuffle and tile slide rest on the CC0 dedication of
  their source recording instead, which also asks for no attribution. The terms it
  cites are OpenAI's Terms of Use and Services Agreement, which are worth a glance at
  submission time in case they have changed.
