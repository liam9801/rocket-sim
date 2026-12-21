class_name WorldTextures
extends RefCounted
## The world noise texture, made once in memory at startup; no image files are
## stored.
##
## `noise_atlas()` is a tileable 128 x 128 RGBA noise tile from a wrapped
## value-noise lattice, with mipmaps so distant ground and roads do not
## shimmer. Each channel has its own lattice density: R is the finest (32 cells
## across the tile), B has 16, G has 8 and A has 5. The world shaders sample
## it as `texture(noise_tex, p / 32.0)`, so ONE tap gives four related scales
## of smooth noise at once: R at scale p, B at p / 2, G at p / 4 and A at about
## p / 6.4. That replaces several hash-noise computations per pixel with one
## texture tap, which is much cheaper on tablet graphics chips. The tile is
## 64 KB in memory (plus its mip chain) and repeats without seams.

const NOISE_SIZE: int = 128
## Lattice cells across one tile for channels R, G, B, A.
const CHANNEL_CELLS: Array[int] = [32, 8, 16, 5]

static var _noise_atlas: ImageTexture = null
## Time taken to build the noise atlas at first use, microseconds.
static var noise_build_usec: int = 0


## Shared noise atlas for the world shaders. Built on first use.
static func noise_atlas() -> ImageTexture:
	if _noise_atlas != null:
		return _noise_atlas
	var t0: int = Time.get_ticks_usec()
	_noise_atlas = build_noise_atlas(NOISE_SIZE)
	noise_build_usec = Time.get_ticks_usec() - t0
	return _noise_atlas


## RGBA8 tile of wrapped smooth value noise. Every channel tiles seamlessly
## because the lattice wraps at its cell count. The mip chain is built once
## here so the shaders can sample with `filter_linear_mipmap`.
static func build_noise_atlas(size: int) -> ImageTexture:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size * size * 4)
	var inv: float = 1.0 / float(size)
	for y in range(size):
		var v: float = (float(y) + 0.5) * inv
		for x in range(size):
			var u: float = (float(x) + 0.5) * inv
			var idx: int = (y * size + x) * 4
			for ch in range(4):
				var n: int = int(round(_value_noise(u, v, CHANNEL_CELLS[ch], ch) * 255.0))
				bytes[idx + ch] = clampi(n, 0, 255)
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _value_noise(u: float, v: float, cells: int, ch: int) -> float:
	var x: float = u * float(cells)
	var y: float = v * float(cells)
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var tx: float = x - float(ix)
	var ty: float = y - float(iy)
	var sx: float = tx * tx * (3.0 - 2.0 * tx)
	var sy: float = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _lattice(ix, iy, cells, ch)
	var b: float = _lattice(ix + 1, iy, cells, ch)
	var c: float = _lattice(ix, iy + 1, cells, ch)
	var d: float = _lattice(ix + 1, iy + 1, cells, ch)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)


static func _lattice(ix: int, iy: int, cells: int, ch: int) -> float:
	var x: int = posmod(ix, cells)
	var y: int = posmod(iy, cells)
	var h: int = (x * 374761393 + y * 668265263 + ch * 69069 + 1013904223) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0
