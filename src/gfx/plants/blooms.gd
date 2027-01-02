extends RefCounted
## See plants.gd. KINDS: how many forms, the colour of every slot (its alpha says what it is: see flora.gd), and the most triangles.
const KINDS := {}

static func draw(_b: MB, _kind: String, _variant: int, _far: bool, _r: RandomNumberGenerator) -> void: pass
