"""slim_pck.py in.pck out.pck: stores files with the same content once (many models carry the same textures)."""
import struct, sys, hashlib
src, dst = open(sys.argv[1], "rb"), open(sys.argv[2], "wb")
head = src.read(20)
magic, ver, *_ = struct.unpack("<4s4I", head)
assert magic == b"GDPC" and ver in (3, 4), (magic, ver)
flags, base, dir_at = struct.unpack("<IQQ", src.read(20))
assert flags & 2 and not flags & 1, flags  # offsets relative to base, directory not encrypted
src.seek(dir_at)
n, = struct.unpack("<I", src.read(4))
files = []
for _ in range(n):
    l, = struct.unpack("<I", src.read(4))
    path = src.read(l)
    off, size, md5, fl = struct.unpack("<QQ16sI", src.read(36))
    files.append([path, off, size, md5, fl])
src.seek(0); dst.write(src.read(base))
new, saved = {}, 0
for f in files:
    src.seek(base + f[1]); data = src.read(f[2])
    assert hashlib.md5(data).digest() == f[3], f[0]
    if data in (b"",) or f[3] not in new:
        dst.write(b"\0" * (-dst.tell() % 16))
        new[f[3]] = dst.tell() - base
        dst.write(data)
    else:
        saved += f[2]
    f[1] = new[f[3]]
dst.write(b"\0" * (-dst.tell() % 16))
at = dst.tell()
dst.write(struct.pack("<I", n))
for path, off, size, md5, fl in files:
    dst.write(struct.pack("<I", len(path)) + path + struct.pack("<QQ16sI", off, size, md5, fl))
dst.seek(20); dst.write(struct.pack("<IQQ", flags, base, at))
print(n, "files,", saved // 10**6, "MB saved")
