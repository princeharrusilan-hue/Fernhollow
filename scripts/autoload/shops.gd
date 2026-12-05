extends Node
## Shops (autoload)
## Opening hours, stock and buying/selling for every shop in data/shops.json.

signal purchased(shop_id: String, entry: Dictionary, qty: int)


func shop(id: String) -> Dictionary:
	return Data.shops.get(id, {})


## {"open": bool, "reason": text shown on the door when closed}
func status(id: String) -> Dictionary:
	var s := shop(id)
	if s.is_empty():
		return {"open": false, "reason": "Closed."}
	var hours := "Open %s to %s" % [Clock.format_hhmm(s.get("open", 900)), Clock.format_hhmm(s.get("close", 1700))]
	var closed_day := int(s.get("closed_weekday", -1))
	var hours_full := hours + (", closed %ss." % Clock.weekday_name(true, closed_day) if closed_day >= 0 else ".")
	var fest := Clock.festival_today()
	if not fest.is_empty():
		return {"open": false, "reason": "Closed today for the %s." % fest.get("name", "festival")}
	if closed_day == Clock.weekday():
		return {"open": false, "reason": "Closed on %ss.\n%s" % [Clock.weekday_name(true, closed_day), hours_full]}
	var now := Clock.hhmm()
	if now < int(s.get("open", 900)) or now >= int(s.get("close", 1700)):
		return {"open": false, "reason": "Closed.\n" + hours_full}
	return {"open": true, "reason": ""}


func is_open(id: String) -> bool:
	return bool(status(id).open)


## Stock entries available right now (season, story and other conditions checked).
func stock(id: String) -> Array:
	var out: Array = []
	for e in shop(id).get("stock", []):
		if Game.check(e):
			out.append(e)
	return out


func entry_name(e: Dictionary) -> String:
	if e.has("upgrade"):
		return str(e.get("name", "Upgrade"))
	return Data.item_name(str(e.get("item", "")))


func entry_icon(e: Dictionary) -> Texture2D:
	if e.has("upgrade"):
		return Data.tex(str(e.get("icon", "")))
	return Data.item_icon(str(e.get("item", "")))


func entry_desc(e: Dictionary) -> String:
	if e.has("desc"):
		return str(e.desc)
	return str(Data.item(str(e.get("item", ""))).get("desc", ""))


## Most of this entry the player could buy in one go (1 for upgrades and single items).
func max_qty(e: Dictionary) -> int:
	if e.has("upgrade") or Data.stack_size(str(e.get("item", ""))) == 1:
		return 1
	return 99


## Buys `qty` of a stock entry. Returns "" on success or the reason it failed.
func buy(shop_id: String, e: Dictionary, qty: int) -> String:
	var price := int(e.get("price", 0)) * qty
	if Game.money < price:
		return "Not enough money."
	if e.has("upgrade"):
		Game.spend(price)
		Game.tool_levels[str(e.upgrade)] = int(e.level)
		Game.notify("Your %s has been upgraded!" % Data.item_name(str(e.upgrade)))
	else:
		var id := str(e.item)
		if not Inventory.can_add(id, qty):
			return "Your inventory is full."
		Game.spend(price)
		Inventory.add(id, qty)
	purchased.emit(shop_id, e, qty)
	return ""


## What this shop pays for one of an item (0 if it doesn't buy it).
func sell_price(shop_id: String, item_id: String) -> int:
	var s := shop(shop_id)
	var rate := float(s.get("buy_rate", 0.0))
	if rate <= 0.0 or not (Data.item_type(item_id) in s.get("buys", [])):
		return 0
	return int(int(Data.item(item_id).get("sell", 0)) * rate)


func sell(shop_id: String, item_id: String, qty: int) -> String:
	var each := sell_price(shop_id, item_id)
	if each <= 0:
		return "This shop doesn't buy that."
	if not Inventory.remove(item_id, qty):
		return "You don't have that many."
	Game.add_money(each * qty)
	return ""
