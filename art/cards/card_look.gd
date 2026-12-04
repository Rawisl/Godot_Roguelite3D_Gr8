class_name CardLook
extends Resource
## Colours of one kind of card, used by CardFrame through FlipCard and the weapon card. The values are listed
## in art/palette.md under "Cards".

## Picture window behind the portrait or icon.
@export var art := Color.BLACK
## Name ribbon and the badge's centre.
@export var ribbon := Color.WHITE
## Text panel under the ribbon.
@export var paper := Color.WHITE
## Name on the ribbon.
@export var title_ink := Color.WHITE
## Count and effect text on the panel.
@export var count_ink := Color.BLACK
