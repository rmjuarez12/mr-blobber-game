class_name Hud
extends CanvasLayer
## Shows the candy supply, short messages and the controls.

const NAMES: Dictionary[Candy.Kind, String] = {
	Candy.Kind.LADDER: "Ladder",
	Candy.Kind.HOLE: "Hole",
	Candy.Kind.PARACHUTE: "Parachute",
}

@onready var _candy_labels: Array[Label] = [%Ladder, %Hole, %Parachute]
@onready var _message: Label = %Message


func show_pouch(pouch: CandyPouch) -> void:
	for kind: Candy.Kind in NAMES:
		var label := _candy_labels[kind]
		var is_selected := kind == pouch.selected
		label.text = "%s%d %s x%d%s" % [
			"[" if is_selected else " ", kind + 1, NAMES[kind], pouch.counts.get(kind, 0),
			"]" if is_selected else " ",
		]
		label.modulate = Candy.COLORS[kind] if is_selected else Color(1.0, 1.0, 1.0, 0.55)


func show_message(text: String) -> void:
	_message.text = text
