class_name CandyPouch
extends Node
## The candy available in a level and which kind is selected.

signal changed

@export var counts: Dictionary[Candy.Kind, int] = {
	Candy.Kind.LADDER: 1,
	Candy.Kind.HOLE: 1,
	Candy.Kind.PARACHUTE: 1,
}

var selected := Candy.Kind.LADDER


func select(kind: Candy.Kind) -> void:
	selected = kind
	changed.emit()


func select_next() -> void:
	select(((selected + 1) % Candy.Kind.size()) as Candy.Kind)


## Removes one selected candy. Returns false if there are none left.
func take_selected() -> bool:
	if counts.get(selected, 0) <= 0:
		return false
	counts[selected] -= 1
	changed.emit()
	return true


func give_back(kind: Candy.Kind) -> void:
	counts[kind] = counts.get(kind, 0) + 1
	changed.emit()
