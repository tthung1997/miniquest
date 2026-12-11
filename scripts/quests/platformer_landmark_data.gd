class_name PlatformerLandmarkData
extends Resource
## Metadata and artwork for a signature structure at a platformer milestone.

@export var id: StringName = &""
@export var display_name: String = ""
@export_range(1, 10000) var milestone_level: int = 50
@export_range(64.0, 260.0, 2.0) var platform_width: float = 136.0
@export var texture: Texture2D
@export var accent_color: Color = Color(0.922, 0.792, 0.459, 1.0)
