class_name MaterialData
extends Resource
## A shared material definition. Heroes save quantities separately by ID.

## Permanent save key; never rename or reuse an issued ID.
@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
## Zero is not a catalyst. Positive values boost weights per step above Common.
@export_range(0.0, 5.0, 0.05, "or_greater") var catalyst_strength: float = 0.0


func is_catalyst() -> bool:
	return not id.is_empty() and is_finite(catalyst_strength) and catalyst_strength > 0.0
