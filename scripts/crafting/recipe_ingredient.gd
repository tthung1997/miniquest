class_name RecipeIngredient
extends Resource
## A material and its quantity in a recipe.

@export var material: MaterialData
@export_range(1, 999, 1, "or_greater") var quantity: int = 1
