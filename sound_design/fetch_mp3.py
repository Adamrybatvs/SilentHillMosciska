"""Changes to an mp3 without decoding it (used by fetch_dni.py): cut_start() drops whole frames, louder() raises the gain
that every frame carries. frames() and cut_start() are the same as in fetch_friday.py."""
BITRATES = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
RATES = [44100, 48000, 32000]


def frames(data):
    i = 0
    if data[:3] == b"ID3":
        i = 10 + ((data[6] & 127) << 21 | (data[7] & 127) << 14 | (data[8] & 127) << 7 | (data[9] & 127))
    while i + 4 <= len(data):
        h = data[i:i + 4]
        if h[0] != 0xFF or h[1] & 0xE0 != 0xE0:
            i += 1
            continue
        rate = RATES[(h[2] >> 2) & 3]
        size = 144 * BITRATES[h[2] >> 4] * 1000 // rate + ((h[2] >> 1) & 1)
        yield i, size, 1152 / rate
        i += size


def cut_start(data, seconds):
    clock, out = 0.0, bytearray()
    for pos, size, length in frames(data):
        if clock >= seconds:
            out += data[pos:pos + size]
        clock += length
    return bytes(out)


def louder(data, steps):
    """`steps` of 1.5 dB, for the 128 kbit/s mono files of ElevenLabs (MPEG 1, layer III, no checksum)."""
    out = bytearray(data)
    for pos, _, _ in frames(data):
        assert out[pos + 1] & 0x1F == 0x1B and out[pos + 3] >> 6 == 3, "not a mono MPEG 1 layer III frame"
        side = int.from_bytes(out[pos + 4:pos + 21], "big")          # 136 bits: 18, then 59 for each of two granules
        for granule in range(2):
            at = 136 - 18 - 59 * granule                             # bits below the start of the granule
            if side >> (at - 12) & 0xFFF:                            # its length; an empty one stays as it is
                gain = side >> (at - 29) & 0xFF
                side += (min(255, gain + steps) - gain) << (at - 29)
        out[pos + 4:pos + 21] = side.to_bytes(17, "big")
    return bytes(out)
