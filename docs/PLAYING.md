# Playing Fernhollow

[Back to the project](../README.md)

## Three save slots

Choose **New Game** to create a farmer in a slot. Starting the farm writes an initial save. Going to bed saves subsequent progress in that slot. **Load Farm** shows all three slots. If you played a single-slot version, its save appears in Slot 1. Settings are shared.

Each slot includes a playable Hallo Farm checkpoint. On a fresh installation, choose its row under **Load Farm**. If a personal farm already occupies that slot, the separate **Checkpoint** button opens the original snapshot after confirmation. Sleeping on a replay replaces only the selected slot. Quit to title before sleeping to leave that personal save intact.

| Slot | Starting point | First action |
|---|---|---|
| 1 · Wren’s heart events | Autumn 5, 10:10 AM. Eight hearts, two letters, all four heart scenes still available. | Face north and enter Petal & Stem. For the other scenes, enter town at 6 PM, the farm between 9 AM and 3 PM, and town again at 7 PM. Avoid festival day for heart scenes. |
| 2 · The Lantern Fair | Autumn 7, 10:10 AM. Three letters, fair still ahead. | Walk east through the gate into town. Hattie gives you the fourth letter during the fair. |
| 3 · Grandpa’s last letter | Autumn 8, 10 AM. Four letters, Wren is your partner. | Press E facing the fishing stump beside the river. Finish the letter to see the partner ending. |

The original snapshots are real Godot saves in `data/checkpoints/slot_1.json` through `slot_3.json`. Personal saves use `user://fernhollow_slot_1.json` through `fernhollow_slot_3.json`. The original `user://fernhollow_save.json` remains available to Slot 1 until a new Slot 1 file is written. On Windows the user folder is `%APPDATA%/Godot/app_userdata/Fernhollow/`.

## Controls

| Key | Action |
|---|---|
| WASD / arrow keys | Move |
| Space / left mouse button | Use the held tool or item (till, water, plant, eat) |
| E | Talk, interact, open doors, harvest, read, use the shipping bin and mailbox |
| G | Give the held item as a gift to the person you're facing |
| 1-9, 0 / mouse wheel | Switch hotbar slot |
| I | Menu (tabs: Items, Skills, People, Journal, Log, Map, Options) |
| J | Journal |
| Esc | Pause menu |

Walking into a door also opens it. Use the arrow keys to move around menus, E or Enter to confirm, Tab to switch tabs and Esc to close.

**Debug keys** work when `debug_keys` is enabled in `data/config.json`.

F1 +1000g, F2 +1 hour, F3 refill energy, F4 Wren +1 heart, F5 water every tile, F6 finish every crop.

## How to play

- Till the field with the hoe, plant seeds, water every day. Crops grow one stage per watered day.
- Hold a crop and press E at the shipping bin by the house. It sells overnight and the morning
  screen shows what you earned.
- **Animals**  
  Grandpa's cows, sheep, pigs and chickens live in the pasture west of the field.
  Stand next to one and press E to pet it (once a day). Animals petted today can produce items the next day. Eggs appear by the coop (press E on them), and pressing E on a cow, sheep or pig
  takes its milk, wool (every 3 days) or a truffle (sometimes). Animals with 3+ hearts give
  large eggs and milk. Their hearts are in the People tab. Town animals can be petted too.
- Every tool use costs energy. Eat bakery food to restore some or go to bed before midnight to restore it all.
  Stay up past 2:00 AM and you'll pass out, waking with less energy and some money gone.
- The town is east along the path. Shops are open 9:00 to 17:00 and each closes one day a week.
  Talk to the shopkeeper at the counter to buy and sell.
- The notice board in the plaza is the calendar (birthdays count triple for gifts, plus the Lantern Fair).
- On Autumn 7, the fair runs from 10 AM to 10 PM in Founder’s Square. Face a counter and press **E**.
  Fold a lantern at Wren’s green stall and light it at the stone hearth, collect a honey bun from Odette,
  or play Tobin’s ring toss. After 7 PM you can start the town’s evening lantern flight at the hearth.
  Landing two of three rings earns 25g once per fair. The second save-slot
  checkpoint starts just before Hattie gives you Grandpa’s fourth letter.
- **Weather**  
  The HUD shows today's weather and the morning screen shows tomorrow's forecast.
  On rainy or stormy days the rain waters every tilled tile, so you can skip the watering can.
- **Field upkeep**  
  Weeds and rocks appear on empty field tiles overnight. Clear them with the
  hoe before you can till those tiles again.
- **Skills & ribbons**  
  Harvesting and shipping earn farming XP and levels (with small rewards).
  Harvesting the same crop many times earns Bronze, Silver then Gold mastery, which raises its
  sell price. The Skills, Log and ribbon lists are in the menu (I).
- **Options**  
  Open Options on the title screen or in the menu to adjust master volume, music and sound toggles,
  fullscreen and text speed. These are saved separately and kept across games.

## Finding your way around

The farmhouse opens onto a stone courtyard with the mailbox and shipping bin on either side.
The driveway connects the pasture, four seedbeds, orchard and pond. Existing crops use their
original farm tile coordinates. Enter Fernhollow to the east and follow the cobbled road to the
market square. Stone stairs climb to the general store, bakery and smithy. Hattie's kitchen
garden and the barn stand a second rise above the shops. The southern lane passes the
florist, with steps up to the school and Fenwick's house. Both bridges lead to the east
bank, where timber steps climb into the windmill yard. Open the Map tab in the inventory
to see the buildings, streets, stairs and your position.
