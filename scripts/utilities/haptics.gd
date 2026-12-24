class_name Haptics
extends RefCounted
## Vibrations courtes. Coupées par le réglage du joueur et hors mobile.

static var enabled := true


static func pulse(milliseconds: int) -> void:
	if enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(milliseconds)
