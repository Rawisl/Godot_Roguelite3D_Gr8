extends Node3D
## What DarkFall draws, for the shader warm-up (ShaderWarmup): it is built in code as the run is lost, and its first
## picture would otherwise wait for the shaders to compile.


func get_warmup_nodes() -> Array[Node]:
	return DarkFall.samples()
