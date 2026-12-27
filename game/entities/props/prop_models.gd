class_name PropModels
extends RefCounted
## Mallas de cajas, torres y portales, hechas por código en `art/props/` con Blender. Cada
## objeto es una superficie; el color propio (arma, enlace, Runner) entra por el material.

const FOLDER := "res://entities/props/models/"
const SURFACE := preload("res://entities/props/prop_surface.gdshader")
const BEAM := preload("res://entities/props/prop_beam.gdshader")

## Archivo → nombre → malla. Leer un GLB cuesta; las decenas de cajas de una sala comparten.
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func mesh(file: String, id: StringName) -> Mesh:
	if not _meshes.has(file):
		_meshes[file] = _read(file)
	return _meshes[file].get(id)


## Material compartido entre los objetos del mismo color: no se cambia por objeto.
static func shared(accent: Color, glow: float = 0.7) -> ShaderMaterial:
	var key: String = "%s/%.2f" % [accent.to_html(), glow]
	if not _materials.has(key):
		_materials[key] = own(accent, glow)
	return _materials[key]


## Material propio, para lo que cambia de color durante la partida.
static func own(accent: Color, glow: float = 0.7, shader: Shader = SURFACE) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"accent", accent)
	if shader == SURFACE:
		material.set_shader_parameter(&"glow", glow)
	return material


static func instance(file: String, id: StringName, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(file, id)
	node.material_override = material
	return node


static func _read(file: String) -> Dictionary:
	var found: Dictionary = {}
	var root: Node = (load(FOLDER + file + ".glb") as PackedScene).instantiate()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		found[StringName(node.name)] = (node as MeshInstance3D).mesh
	root.free()
	return found
