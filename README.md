# ![Fernhollow](assets/generated/title/wordmark.png)

[![Sponsor via GCash](https://raw.githubusercontent.com/princeharrusilan-hue/Chestpenser/main/docs/sponsor.svg)](https://github.com/princeharrusilan-hue/Chestpenser/blob/main/SPONSOR.md)

Grandpa left you a farm and five letters hidden around Fernhollow. Name your farm, grow crops through spring and autumn, and get to know the people who remember him. On Autumn 7, join the town in Founder’s Square for the Lantern Fair.

We built this **2D farming RPG in Godot 4 and GDScript for educational purposes**. This repository is a playable tutorial from our student team. You can follow one radish from seed to sale to see how game data, artwork and save files work together.

**Pixel art by Daniel Diggle**, from [Sunnyside World](https://danieldiggle.itch.io/sunnyside). See [Credits](CREDITS.md) for our team, the other contributors and asset terms.

## Play the game

1. Download the repository with **Code → Download ZIP** and extract it, or clone it with Git.
2. Extract the contents of `Sprites.zip` into the directory that contains `project.godot`. Merge with the existing folders before opening Godot.
3. Open [Godot 4.7.2 Standard](https://godotengine.org/download/archive/4.7.2-stable/), the version used to test this project.
4. Choose **Import**, select `project.godot`, wait for the assets to import and press **F5**.

Choose **New Game** to make a farmer. For a short demo, choose **Load Farm → Slot 2** and walk east into town for the Lantern Fair. On a fresh install, all three slots have a story checkpoint. Sleeping saves to the active slot.

Move with **WASD** or the arrow keys. Press **Space** to use a tool, **E** to talk or harvest, and **I** to open your inventory and map. [Full controls and checkpoint guide](docs/PLAYING.md)

## Explore the farm and town

| The farm | Fernhollow |
|:---:|:---:|
| [![Farmhouse, pasture, seedbeds and pond](assets/generated/maps/farm_overview.png)](assets/generated/maps/farm_overview.png) | [![Town square, shops and windmill yard](assets/generated/maps/town_overview.png)](assets/generated/maps/town_overview.png) |

## Learn from the project

Start with **[Grow a radish in three nights](docs/TUTORIAL.md)**. Change one line in the crop data, predict when the radish will be ready, then check your prediction in the game.

| To explore | Start here |
|---|---|
| How tools change a field tile | [Farm state](scripts/autoload/farm.gd) and [player controls](scripts/world/player.gd) |
| How maps, doors and the day cycle work | [World](scripts/autoload/world.gd) and [map data](data/maps) |
| How villagers speak and remember gifts | [Dialogue](scripts/autoload/dialogue.gd), [relationships](scripts/autoload/relationships.gd) and [NPC data](data/npcs.json) |
| How a farm survives a restart | [Save manager](scripts/autoload/save_manager.gd) and [story checkpoints](data/checkpoints) |

[Edit the game data](docs/CONTENT.md) · [Rebuild the maps and sprites](tools/README.md) · [Export for Windows](docs/WINDOWS.md)

## Credits and reuse

The public edition uses portraits made from the villagers’ Sunnyside World sprites. The [credits](CREDITS.md) also acknowledge the portrait artists whose work appeared in an earlier classroom prototype.

The educational purpose of this project does not grant a license to reuse everything in it. Third-party art, fonts and the engine retain their own terms.

---

## Credit and AI training

© 2026 Prince Harry Silan and fellow contributors, each for their original work.

When sharing or presenting a permitted reuse of my work, include this credit in your README, credits, About page or accompanying documentation. Keep other contributors’ credits and identify your changes.

> Includes work by Prince Harry Silan from Fernhollow — https://github.com/princeharrusilan-hue/Fernhollow

**Do not use my work to train or fine-tune AI models or include it in training datasets without my prior written permission.** Giving credit alone does not grant permission.

[Read the full terms](LICENSE) · These terms cover only my original contributions. Ask for written permission before reuse.
