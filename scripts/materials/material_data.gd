class_name MaterialData
extends Resource
## A shared material definition. Heroes save quantities separately by ID.

## Permanent save key; never rename or reuse an issued ID.
@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
