# Move recipes

Run commands from the skill directory. Start with the generated source in a new folder.

~~~sh
python3 scripts/character.py init ../comet --format v3 --id studio.comet --name Comet
python3 scripts/character.py moves 招2
python3 scripts/character.py moves k1
~~~

## Tune down + U

Compare the generated fighter.json with [the v3 patch](../assets/starter/v3.json). The patch merges individual attacks and overlay tracks into the [v2 starter](../assets/starter/fighter.json). Edit the generated file. Avoid duplicate JSON keys.

- `moves 招2` prints the template range 9..45 inclusive and its equivalent half-open window `["招2", 9, 46]`. The starter narrows this to [11, 15). Its skip jumps from age 3 to 8. Keep events on the original timeline. Never skip over an essential cost, contact, release, or cancel.
- The box [14, -42, 120, 20] reaches 134 units forward. A width of 156 reaches 170. The beam follows the box. Move the independent sparkle overlay to x = 170 too. For a different duration, match the overlay start and cells to the new window. Increasing reach has no effect with an explicit box.
- `moves k1` returns two labels. Changing attacks.k1 modifies both. Setting a hits.k1.window for just one label suppresses that key on the other. Use a label-specific overlay for purely visual edits.

## Replace U with a grab

Merge these entries into the existing hits and moves maps of a v3 starter. Keep poses.招1. This example requires no auxiliary files. Change the pose sequence to show the reach, pull and throw.

~~~json
{
  "hits": {"zh1": {"disabled": true}},
  "moves": {
    "招1": {
      "grab": {
        "open": 6, "close": 14, "release": 23, "end": 32,
        "reach": [5, 12, 39, 78], "box": [-16, -46, 50, 39],
        "damage": [24, 88], "pull": 44, "stun": 700,
        "impulse": [11, 12], "impact": "up"
      }
    }
  }
}
~~~

The origin travels from x = 39 to 78 over ages 5–12. The box is relative to that moving origin. Contact is attempted at ages 6–13. The throw at 23 requires the opponent to remain caught. Test a miss, guard, interruption, KO on contact, both facings and the wall. An optional tether adds artwork. See [field definitions](catalog.json) for its sheet layout parameters.

## Add sound and close-ups

Put voice.wav and faces.png beside fighter.json and list both in assets. Use a mono PCM16 22050 Hz recording up to 10 seconds. Add `"audio": [[11, "voice.wav"]]` to moves.招2 to play at the first live age. Test with the template sound before choosing the global mute_template flag. For a 3-column, single-row PNG with a 2-pixel inner margin use `"cutins": {"必杀": ["faces.png", 3, 1, 0, 2]}`. Remove unused asset entries.

## Verify each edit

~~~sh
python3 scripts/character.py check ../comet
python3 scripts/character.py pack ../comet ../comet.bvnchar
~~~

For `no overlap`, query the key and compare both window endpoints. For `empty cell`, check alpha in the reported atlas cell. For an unknown asset, check spelling, case, extension and the assets list. Import into Training and test at contact distance and one step beyond. Package validation cannot confirm controller timing or visual quality.
