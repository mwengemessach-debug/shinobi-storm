extends SceneTree
## Renders the Android launcher icons from SVG sources. Run once, headless:
##   godot --headless --path . --script res://tools/make_icons.gd

const OUT := "res://assets/icon/"

const DEFS := """<defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#2b1d52"/>
      <stop offset="1" stop-color="#120b18"/>
    </linearGradient>
    <linearGradient id="steel" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#f4f7fb"/>
      <stop offset="1" stop-color="#8f9bb3"/>
    </linearGradient>
  </defs>"""

const SCARF := '<path d="M40 170 C70 120 120 150 150 118 C170 96 196 110 216 96 L216 150 C190 160 168 150 146 170 C112 198 76 176 40 204 Z" fill="#e23b4e"/>'

const STAR := '<g transform="translate(128 128)"><path d="M0 -92 L22 -22 L92 0 L22 22 L0 92 L-22 22 L-92 0 L-22 -22 Z" fill="url(#steel)" stroke="#140c1c" stroke-width="8" stroke-linejoin="round"/><circle r="17" fill="#140c1c"/><circle r="7" fill="#6fe3ff"/></g>'


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Legacy launcher icon: the full project icon.
	_save(FileAccess.get_file_as_string("res://icon.svg"), 192.0 / 256.0, "icon_192.png")
	# Adaptive icon layers are 432 px with the artwork kept inside the mask.
	_save(_svg(432, "-72 -72 400 400", DEFS + SCARF + STAR), 1.0, "foreground_432.png")
	_save(_svg(432, "-40 -40 336 336", DEFS + '<rect x="-40" y="-40" width="336" height="336" fill="url(#bg)"/><circle cx="190" cy="66" r="34" fill="#ffd98a" opacity="0.9"/>'), 1.0, "background_432.png")
	quit()


func _svg(size: int, view_box: String, body: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s">%s</svg>' % [size, size, view_box, body]


func _save(svg: String, scale: float, file_name: String) -> void:
	var img := Image.new()
	var err := img.load_svg_from_string(svg, scale)
	if err != OK:
		push_error("could not render %s (%d)" % [file_name, err])
		return
	img.save_png(ProjectSettings.globalize_path(OUT + file_name))
	print("wrote ", file_name, " ", img.get_width(), "x", img.get_height())
