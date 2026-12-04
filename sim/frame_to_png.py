"""Convert a frame dump from tb_frame.v (640x480 lines of 12-bit hex) to a PNG."""
import sys
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
vals = [int(line, 16) for line in open(src) if line.strip()]
assert len(vals) == 640 * 480, f"expected 307200 pixels, got {len(vals)}"
img = Image.new("RGB", (640, 480))
img.putdata([(((v >> 8) & 15) * 17, ((v >> 4) & 15) * 17, (v & 15) * 17) for v in vals])
img.save(dst)
print("wrote", dst)
