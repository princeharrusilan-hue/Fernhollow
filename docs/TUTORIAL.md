# Grow a radish in three nights

[Back to Fernhollow](../README.md) · [Controls and save slots](PLAYING.md)

Why does the radish reach its fourth picture after just three nights? In this lesson, you’ll trace an index in a JSON list to the sprite on the field, then change how long the crop takes to grow.

The crop pictures are from [Sunnyside World by Daniel Diggle](https://danieldiggle.itch.io/sunnyside).

## 1. Plant a test crop

Start **New Game** in an unused slot. In spring, you start with six radish seeds. Outside, face a seedbed and use **Space** with the hoe, the seeds and then the watering can. Switch tools using the number keys or mouse wheel. If you see a rock or weed, clear it with the hoe first.

Return to bed and press **E** to sleep. Check the same tile each morning. Make sure it’s watered before each night. Rain can water it for you. A dry night leaves the crop at the same stage.

## 2. Match each morning to a sprite

Open [data/crops.json](../data/crops.json) and find the radish. Its `stages` list is `[0, 2, 3, 4]`. The tile stores a position in this list, starting at zero. The number at that position selects the image.

| Watered nights | Position in the list | Image on the field | Ready? |
|---|---|---|---|
| 0 | 0 | `radish_00.png` | No |
| 1 | 1 | `radish_02.png` | No |
| 2 | 2 | `radish_03.png` | No |
| 3 | 3 | `radish_04.png` | Yes |

In [farm.gd](../scripts/autoload/farm.gd), read `plant()`, `new_day()`, `stage_frame()` and `is_ready()` in that order. Planting sets `growth` to zero. A watered night increments it until it reaches the last index. A spring crop can wither at the change of season, so start early in spring.

## 3. Harvest and sell

Face the mature radish and press **E**. Hold it at the shipping bin by the farmhouse and press **E** again. Sleep and check the morning total. One radish, with no mastery bonus, earns **32g**. The picked radish has the inventory icon `radish_05.png` and its price in [items.json](../data/items.json).

In [world.gd](../scripts/autoload/world.gd), `end_day()` sells the bin, advances the day, updates the field and writes a save. [save_manager.gd](../scripts/autoload/save_manager.gd) calls `Farm.to_dict()` to save tile states. Loading restores them through `Farm.from_dict()`.

## 4. Change one value

In a copy of the project, change only the radish’s `stages` to `[0, 2, 2, 3, 4]`. Restart the game and plant a new radish in a spare slot. Predict what you’ll see after the second watered night and when you’ll be able to harvest.

<details>
<summary>Check your prediction</summary>

After night two, the picture still shows frame 2. The index advanced, but two consecutive entries select that same picture. Harvest now takes four watered nights. The price stays at 32g before bonuses because the sale price lives in a different file.

</details>

Restore `[0, 2, 3, 4]` when you finish. Editing the list changes how the game interprets every growing radish, including ones in saved games.
