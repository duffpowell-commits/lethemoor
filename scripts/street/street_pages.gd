extends RefCounted
## What is nailed up on the two nights, by tile. Same look as letters.gd's pages.
const Letters = preload("res://scripts/letters.gd")

const AT := {
	1: {Vector2i(7, 24): 0, Vector2i(9, 15): 1},      # Martha Hale, then Ada
	4: {Vector2i(11, 17): 3},
}

const LAMPS := {
	"head": "A PAGE, STILL DRY",
	"body": "We were told to leave the lamps unlit, and we were obedient, and for a season we slept.\n\nBut there is a standing-about beneath our windows now, as of persons at a landing; and my girl asks me why not one of them will ever sit down.",
	"sign": "Martha Hale, of the Rope Walk",
	"paper": "page_1", "ink": Color("#3b2a17"), "head_ink": Color("#5b3a1c"), "tilt": 1.1, "width": 480,
}


static func page(chapter: int, tile: Vector2i) -> Dictionary:
	var n: int = AT.get(chapter, {}).get(tile, 0)
	return LAMPS if n == 3 else Letters.PAGES[n]
