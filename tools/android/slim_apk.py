"""slim_apk.py in.apk out.apk: stores textures with the same content once and limits them to 1024 pixels.

The models carry many copies of the same textures, so the plain export is 1.4 GB. The result has to be aligned and signed
again, tools/android/build_apk.sh does that."""
import hashlib, re, struct, sys, zipfile

MAX_SIDE = 1024
INDEX = "assets/assets.sparsepck"


def chain(w: int, h: int, block: int) -> list[int]:
    sizes = [((w + 3) // 4) * ((h + 3) // 4) * block]
    while w > 1 or h > 1:
        w, h = max(1, w // 2), max(1, h // 2)
        sizes.append(((w + 3) // 4) * ((h + 3) // 4) * block)
    return sizes


def shrink(data: bytes) -> bytes:
    """Cuts the largest mip levels off a compressed Godot texture."""
    if data[:4] != b"GST2":
        return data
    ver, tw, th, *rest = struct.unpack("<8I", data[4:36])
    kind, w, h, mips, fmt = struct.unpack("<IHHII", data[36:52])
    body = data[52:]
    if kind != 0 or mips < 2 or max(w, h) <= MAX_SIDE or w & (w - 1) or h & (h - 1):
        return data
    sizes = next((c for c in (chain(w, h, 8), chain(w, h, 16)) if sum(c[:mips + 1]) == len(body)), None)
    assert sizes, (w, h, mips, fmt, len(body))
    while max(w, h) > MAX_SIDE:
        body, sizes = body[sizes[0]:], sizes[1:]
        w, h, mips = max(1, w // 2), max(1, h // 2), mips - 1
    return data[:4] + struct.pack("<8I", ver, w, h, *rest) + struct.pack("<IHHII", kind, w, h, mips, fmt) + body


def main() -> None:
    src = zipfile.ZipFile(sys.argv[1])
    index = src.read(INDEX)
    at, = struct.unpack("<Q", index[32:40])
    out = zipfile.ZipFile(sys.argv[2], "w", allowZip64=False)
    first: dict[bytes, str] = {}  # content -> the file that is kept
    same: dict[str, str] = {}  # dropped file -> kept file
    changed: dict[str, tuple[int, bytes]] = {}
    entries = [i for i in src.infolist() if not i.filename.startswith("META-INF/ANDROIDD") and i.filename not in ("META-INF/MANIFEST.MF", INDEX)]
    for i in sorted(entries, key=lambda i: i.filename.endswith(".import")):
        data = src.read(i)
        name = i.filename.removeprefix("assets/")
        if name.endswith(".ctex"):
            data = shrink(data)
            key = hashlib.md5(data).digest()
            if first.setdefault(key, name) != name:
                same[name] = first[key]
                continue
        elif name.endswith(".import"):
            data = re.sub(r"res://([^\"]+\.ctex)", lambda m: "res://" + same.get(m[1], m[1]), data.decode()).encode()
        if len(data) != i.file_size or name.endswith(".import"):
            changed[name] = (len(data), hashlib.md5(data).digest())
        out.writestr(i.filename, data, i.compress_type)
    count, = struct.unpack("<I", index[at:at + 4])
    p, kept, body = at + 4, 0, b""
    for _ in range(count):
        n, = struct.unpack("<I", index[p:p + 4])
        raw = index[p + 4:p + 4 + n]
        off, size, md5, flags = struct.unpack("<QQ16sI", index[p + 4 + n:p + 40 + n])
        p += 40 + n
        name = raw.rstrip(b"\0").decode()
        if name in same:
            continue
        size, md5 = changed.get(name, (size, md5))
        body += struct.pack("<I", n) + raw + struct.pack("<QQ16sI", off, size, md5, flags)
        kept += 1
    out.writestr(INDEX, index[:at] + struct.pack("<I", kept) + body, zipfile.ZIP_STORED)
    out.close()
    print(len(same), "double textures dropped,", kept, "files kept")


main()
