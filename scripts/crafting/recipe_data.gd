class_name RecipeData
extends Resource
## A reusable recipe definition. Heroes store only its permanent ID.

const DIRECTORY: String = "res://resources/recipes"

## Permanent save key; never rename or reuse an issued ID.
@export var id: StringName = &""
@export var ingredients: Array[RecipeIngredient] = []
@export var accepts_catalyst: bool = false
## Relative crafting weights keyed by rarity ID. At least two must be positive.
@export var rarity_weights: Dictionary[StringName, float] = {}

@export_group("Output")
## Set exactly one output. Armour uses the class's own art pool.
@export var weapon: WeaponData
@export var boots: BootsData
@export var armour_class: ClassData


## Every authored recipe; adding a .tres needs no change to the crafting code.
static func all() -> Array[RecipeData]:
	var recipes: Array[RecipeData] = []
	var ids: Array[StringName] = []
	var files: PackedStringArray = ResourceLoader.list_directory(DIRECTORY)
	files.sort()
	for file: String in files:
		if not file.ends_with(".tres"):
			continue
		var data: Resource = load(DIRECTORY.path_join(file))
		if data is not RecipeData or data.id.is_empty() or ids.has(data.id):
			push_error("RecipeData: invalid or duplicate recipe in %s." % file)
			continue
		ids.append(data.id)
		recipes.append(data)
	return recipes
