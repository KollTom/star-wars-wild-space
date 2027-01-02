# Writes VireliaPlaces.DOORS from rooms.json, the list that build_places.py leaves. Run after a full build.
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../scripts/worlds/virelia_places.gd")
NAMES = {  # room as in places_rooms.py: id, name, heights of its floors above the foot of the door
    "temple1": ("temple", "Temple of Sylvan Spire", (0.6, 6.2, 12.1, 17.0, 22.7)),
    "canopy_inn": ("canopy_inn", "The Inn under the Tree", (0.1,)),
    "childrens_house": ("childrens_house", "Children's House", (0.1,)),
    "lantern_workshop": ("lantern_workshop", "Lantern Workshop", (0.1,)),
    "mistwood_hut": ("mistwood_hut", "Dov's Hut", (0.1,)),
    "ranger_lodge": ("ranger_lodge", "Ranger Lodge", (0.1, 2.95)),
}


def vec(p):
    return "Vector3(%s, %s, %s)" % tuple(round(float(q), 2) for q in p)


def main():
    with open(os.path.join(HERE, "rooms.json")) as f:
        spots = json.load(f)
    doors = {s["room"]: s for s in spots if s["kind"] == "door"}
    assert set(doors) == set(NAMES), set(doors) ^ set(NAMES)
    out = ["const DOORS: Dictionary = {"]
    for room, (key, name, floors) in NAMES.items():
        d = doors[room]
        out.append("\t%s: {" % json.dumps(key))
        out.append("\t\t\"name\": %s, \"pos\": %s, \"yaw\": %s," % (json.dumps(name), vec(d["pos"]), float(d["yaw"])))
        out.append("\t\t\"floors\": [%s]," % ", ".join(str(round(d["pos"][1] + f, 2)) for f in floors))
        out.append("\t\t\"spots\": [")
        for s in spots:
            if s["room"].rstrip("0123456789") == room.rstrip("0123456789") and s is not d:
                out.append("\t\t\t[%s, \"%s\", %s, %s]," % (json.dumps(s["name"]), s["kind"], vec(s["pos"]), float(s["yaw"])))
        out += ["\t\t],", "\t},"]
    out.append("}")
    with open(OUT) as f:
        text = f.read()
    new, n = re.subn(r"const DOORS: Dictionary = \{.*?\n\}", lambda m: "\n".join(out), text, flags=re.S)
    assert n == 1, "DOORS not found"
    with open(OUT, "w") as f:
        f.write(new)


if __name__ == "__main__":
    main()
