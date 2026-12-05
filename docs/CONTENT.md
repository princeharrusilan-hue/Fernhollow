# Editing game data

[Back to the project](../README.md)

## Adding content without code

| To add... | Edit |
|---|---|
| An item, seed or food | `data/items.json` |
| A crop (growth days, seasons) | `data/crops.json` (+ a seed in items.json, + a shop stock line) |
| Shop stock, prices, hours, closed day, unlock conditions | `data/shops.json` |
| A villager, schedule, birthday, gift tastes | `data/npcs.json` (+ a sprite and portrait) |
| Everyday dialogue | `data/dialogue.json` |
| A romance NPC (tastes, heart events, bouquet) | `data/romance.json`, and `"romance": true` in npcs.json |
| Story beats, Grandpa's letters, cutscenes | `data/story.json` |
| Mail | `data/mail.json` |
| Villager requests (journal) | `data/requests.json` |
| Festivals | `data/calendar.json` |
| Animal products, petting, how often they produce | `data/animals.json` (animals themselves are placed in `tools/build_maps.py`) |
| Music, location ambience and interaction sounds | Original music and effects synthesized for Fernhollow in `assets/audio/`. Edit cue paths and mix levels in `data/audio.json`. The Music switch controls the score. Sound effects controls ambience and action cues. |
| Season length, energy costs, start money, clock speed | `data/config.json` |

Condition names in these files include `season`, `seasons`, `min_day`, `min_story`, `max_story`,
`flag`, `not_flag`, `min_hearts`, `max_hearts`, `partner`, `tool_level`.
