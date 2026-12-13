extends "res://tests/test_case.gd"

const Hand = preload("res://scripts/core/hand.gd")

const IDS := ["a", "b", "c", "d", "e", "f", "g", "h"]


func test_split_into_pages_and_reserve() -> void:
	var h = Hand.new(IDS, 4, 1)
	check_eq(h.pages.size(), 4)
	check_eq(h.reserve.size(), 4)
	var all: Array = h.pages + h.reserve
	all.sort()
	check_eq(all, IDS, "every spell appears once")


func test_same_seed_same_order() -> void:
	var h1 = Hand.new(IDS, 4, 42)
	var h2 = Hand.new(IDS, 4, 42)
	check_eq(h1.pages + h1.reserve, h2.pages + h2.reserve)


func test_use_page_refills_and_cycles() -> void:
	var h = Hand.new(IDS, 4, 7)
	var next: String = h.next_in_reserve()
	var cast: String = h.pages[2]
	check_eq(h.use_page(2), cast)
	check_eq(h.pages[2], next, "page refilled from front of reserve")
	check_eq(h.reserve[h.reserve.size() - 1], cast, "cast spell goes to the back")
	check_eq(h.pages.size() + h.reserve.size(), 8, "deck size unchanged")
