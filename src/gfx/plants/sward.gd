extends RefCounted
## Grass and sedge, nearly white: every tuft is given the colour of its own ground. See plants.gd; flora.gd has the plain ones.
const KINDS := {
	"grass": {"forms": 2, "most": 680, "paint": {"leaf_low": Color(0.66, 0.68, 0.62, Flora.BLADE), "leaf": Color(0.82, 0.83, 0.78, Flora.BLADE), "leaf_high": Color(1.0, 1.0, 0.93, Flora.BLADE),
		"stem": Color(0.94, 0.90, 0.70, Flora.BLADE), "seed": Color(1.0, 0.90, 0.66, Flora.BLADE), "heart": Color(0.66, 0.84, 0.58, Flora.BLADE)}},
	"sedge": {"forms": 1, "most": 420, "paint": {"leaf_low": Color(0.62, 0.62, 0.54, Flora.BLADE), "leaf": Color(0.76, 0.76, 0.66, Flora.BLADE), "leaf_high": Color(1.0, 0.97, 0.80, Flora.BLADE),
		"stem": Color(0.90, 0.84, 0.62, Flora.BLADE), "seed": Color(0.74, 0.58, 0.38, Flora.BLADE)}},
}

static func draw(_b: MB, _kind: String, _variant: int, _far: bool, _r: RandomNumberGenerator) -> void: pass
