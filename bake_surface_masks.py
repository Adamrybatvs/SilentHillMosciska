"""Bake seamless linear surface masks. Run with Blender's bundled Python (NumPy)."""
from pathlib import Path
import struct
import zlib
import numpy as np

size = 1024
rng = np.random.default_rng(216)
y = np.fft.fftfreq(size)[:, None] * size
x = np.fft.rfftfreq(size)[None, :] * size


def field(low, high, slope, stretch=1):
    frequency = np.hypot(x, y * stretch)
    spectrum = np.fft.rfft2(rng.standard_normal((size, size)))
    spectrum *= np.exp(-(frequency / high)**2) / np.maximum(low, frequency)**slope
    a = np.fft.irfft2(spectrum)
    return (a - a.mean()) / a.std()


def chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))


# R: aggregate and pores, G: weathering, B: fibres and rain streaks.
grain = field(67, 470, 0.8)
grain -= 1.4 * np.maximum(0, field(82, 185, 1.2) - 1.1)
cloud = field(3, 230, 1.2)
fibres = field(18, 360, 1.05, 14)
pixels = np.clip(128 + 42 * np.stack((grain, cloud, fibres), axis=2), 0, 255).astype('uint8')
rows = b''.join(b'\0' + row.tobytes() for row in pixels)
header = struct.pack('>IIBBBBB', size, size, 8, 2, 0, 0, 0)
target = Path(__file__).parent / 'godot/textures/surface_masks.png'
target.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) +
                   chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b''))
