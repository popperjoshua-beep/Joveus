extends RefCounted
## A wizard's spellbook: a shuffled deck split into open pages (the hand) and
## a reserve queue.
##
## Casting from a page refills that page with the front of the reserve, and
## the cast spell goes to the back of the reserve, so the 8 spells keep
## cycling in the order they were shuffled.
## Flipping the book only previews the next reserve spell (DESIGN.md assumption).

var pages: Array = []    # spell ids, one per open page
var reserve: Array = []  # spell ids, front is next


func _init(spell_ids: Array, hand_size: int, rng_seed: int) -> void:
	var deck := spell_ids.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	# Fisher-Yates with our own RNG so a seed always gives the same order.
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	pages = deck.slice(0, hand_size)
	reserve = deck.slice(hand_size)


## The spell the next refill will bring in (what a flip shows).
func next_in_reserve() -> String:
	return reserve[0] if not reserve.is_empty() else ""


## Index of the open page holding a spell, or -1.
func page_of(spell_id: String) -> int:
	return pages.find(spell_id)


## Casts the spell on a page: refills the page and cycles the spell to the
## back of the reserve. Returns the cast spell id.
func use_page(index: int) -> String:
	var spell_id: String = pages[index]
	if reserve.is_empty():
		return spell_id
	pages[index] = reserve.pop_front()
	reserve.push_back(spell_id)
	return spell_id
