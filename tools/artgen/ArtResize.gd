class_name ArtResize
## Image resizing shared by the shipped art code and the pre-render (ADR 0053 section 5): it lives
## in `tools/artgen` because that ships and `tools/prerender` does not.


## `image` at `size` with Lanczos on premultiplied alpha, so no dark rim comes in from the clear
## texels around a picture; unchanged at its own size.
static func lanczos(image: Image, size: Vector2i) -> Image:
	if image.get_size() == size:
		return image
	var copy: Image = image.duplicate()
	copy.premultiply_alpha()
	copy.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var data: PackedByteArray = copy.get_data()
	for at: int in range(0, data.size(), 4):
		var a: int = data[at + 3]
		for c: int in 3:
			data[at + c] = 0 if a == 0 else mini(255, int(round(data[at + c] * 255.0 / a)))
	copy.set_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
	return copy
