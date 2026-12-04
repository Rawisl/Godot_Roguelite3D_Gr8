class_name CardLook
extends Resource
## Colours of one kind of wave card (or of the back), used by FlipCard. The values are listed in
## art/palette.md under "Wave cards".

## Card face.
@export var paper := Color.WHITE
## Card edge and name plate.
@export var border := Color.BLACK
## Ornament lines of art/shaders/card_pattern.gdshader.
@export var lines := Color.BLACK
## Ornament accents and the name plate's rim.
@export var accent := Color.BLACK
## Name and traits text.
@export var title_ink := Color.BLACK
## Count and effect text.
@export var count_ink := Color.BLACK
