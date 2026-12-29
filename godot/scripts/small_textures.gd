class_name SmallTextures extends ResourceFormatLoader
## The Textures setting (`q_tex`): Med and Low load the clay models' big maps without their largest sizes, so they never reach the
## graphics card. An imported map (.ctex) holds itself at full size, then at half, a quarter and so on; this reads from further in.
## Only the clay maps (three quarters of all texture memory): scripts read the pixels of people's maps. High leaves everything to Godot.
## A map already loaded keeps its size until the game starts again.

const HEAD := 52          ## bytes before the pixels: Godot's "GST2" header (36), then storage, width, height, mipmaps and format
const RAW := 0            ## the storage kind of maps compressed for the graphics card
const BIG := 4096
const MIDDLE := 2048

static var steps := 0     ## how many halvings a BIG map gets, 0 to 2; a MIDDLE one gets one less
static var _on: SmallTextures


## Quality.renderer calls this with the setting. The first call puts the loader before Godot's own.
static func use(halvings: int) -> void:
	steps = halvings
	if _on == null and steps > 0:
		_on = SmallTextures.new()
		ResourceLoader.add_resource_format_loader(_on, true)


func _get_recognized_extensions() -> PackedStringArray:
	return ["ctex"]


func _recognize_path(path: String, _type: StringName) -> bool:
	return steps > 0 and path.get_extension() == "ctex" and "Clay" in path.get_file()


func _handles_type(type: StringName) -> bool:
	return type in [&"Texture2D", &"CompressedTexture2D"]


func _get_resource_type(path: String) -> String:
	return "CompressedTexture2D" if path.get_extension() == "ctex" else ""


## An error here is no failure: Godot then goes on to its own loader, which loads the map whole.
func _load(path: String, _original: String, _threads: bool, _cache: int) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() <= HEAD or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return ERR_FILE_UNRECOGNIZED
	f.seek(36)
	var kind := f.get_32()
	var w := f.get_16()
	var h := f.get_16()
	var mips := f.get_32()
	var format := f.get_32() as Image.Format
	var side := maxi(w, h)
	var cut := steps if side >= BIG else steps - 1 if side >= MIDDLE else 0
	if kind != RAW or cut < 1 or mips <= cut:
		return ERR_SKIP
	var skip := 0
	for i in cut:
		skip += _bytes(w >> i, h >> i, format)
	f.seek(HEAD + skip)
	var img := Image.create_from_data(w >> cut, h >> cut, true, format, f.get_buffer(f.get_length() - HEAD - skip))
	return ERR_FILE_CORRUPT if img == null or img.is_empty() else ImageTexture.create_from_image(img)


## One size of a map, in blocks of 4 by 4 pixels: 8 bytes each in the two small formats, 16 in the others.
static func _bytes(w: int, h: int, format: Image.Format) -> int:
	return ((w + 3) >> 2) * ((h + 3) >> 2) * (8 if format in [Image.FORMAT_DXT1, Image.FORMAT_RGTC_R] else 16)
