"""Builds the hero models, hair styles, armour and helmets.

    python3 tools/character_sculpt/build_heroes.py [--size 2048] [name ...]
Names: hero file names without "hero_", "hair", "gear"; nothing = everything.
Heroes keep the skeleton and animations of the GLB they replace, byte for byte; only the mesh and its materials change.
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

for v in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS'):
    os.environ.setdefault(v, '1')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import anatomy as A  # noqa: E402
import hair as H  # noqa: E402
from sculpt import Glb, V, build, triangles  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CHARS = os.path.join(ROOT, 'assets', 'models', 'characters')

# The game finds these by name (scripts/player/hero_appearance.gd) and recolours them.
MATS = {
    'TunicSand': dict(color=(.80, .72, .60), rough=.90), 'PonchoOchre': dict(color=(.62, .34, .20), rough=.90),
    'LeatherDark': dict(color=(.34, .24, .17), rough=.72), 'ArmorDurasteel': dict(color=(.62, .65, .69), rough=.42, metal=.55),
    'TrimBrass': dict(color=(.80, .60, .32), rough=.38, metal=.75), 'SkinWarm': dict(color=(.80, .60, .48), rough=.68),
    'HairUmber': dict(color=(.24, .15, .10), rough=.72), 'HairBrows': dict(color=(.22, .14, .10), rough=.80),
    'JetpackGlow': dict(color=(.30, .78, 1.0), rough=.3, glow=True), 'EyeWhite': dict(color=(1, 1, 1), rough=.22),
    'EyeIris': dict(color=(.25, .48, .66), rough=.14),
}
# Head gear that goes with a hero: "Band" stays with any hair style, "Tie" only with the hero's own; helmets hide both.
MATS.update(HairBandBrass=MATS['TrimBrass'], HairTieBrass=MATS['TrimBrass'], HairBandGlow=MATS['JetpackGlow'],
            HairBandStrap=dict(color=(.26, .19, .15), rough=.75), HairTieWrap=dict(color=(.46, .36, .28), rough=.9))
# Worn on the chest and shoulders: the game hides these under armour.
MATS.update(PonchoVest=MATS['PonchoOchre'], LeatherVest=MATS['LeatherDark'], ArmorVest=MATS['ArmorDurasteel'],
            TrimVest=MATS['TrimBrass'], JetpackVest=MATS['JetpackGlow'])
HAIR_MATS = {'HairUmber': MATS['HairUmber'], 'Accent': MATS['PonchoOchre'], 'Skin': MATS['SkinWarm'],
             'Leather': MATS['LeatherDark'], 'Brass': MATS['TrimBrass']}


def hero(name, size):
    import heroes
    t = time.time()
    spec, tint = heroes.HEROES[name]
    path = os.path.join(CHARS, 'hero_%s.glb' % name)
    prims, alb, nrm = build(spec(), size)
    g = Glb(path)
    mats = {k: dict(v, color=tint.get('PonchoOchre' if k == 'PonchoVest' else k, v['color'])) for k, v in MATS.items()}
    mesh = g.mesh('HeroExileMesh', prims, mats, alb, nrm, A.JOINTS)
    node = next(n for n in g.j['nodes'] if 'mesh' in n)
    assert [g.j['nodes'][k]['name'] for k in g.j['skins'][node['skin']]['joints']] == A.JOINTS
    node['mesh'] = mesh
    g.save(path)
    print('%s: %d triangles, %d KB, %.0f s' % (name, triangles(prims), os.path.getsize(path) // 1024, time.time() - t), flush=True)


def rigid(path, name, parts, mats, size, origin=(0, 0, 0), scale=1.0, back=False):
    """A mesh without a skeleton. back=True turns it to face +z, as the game's armour and helmet sockets expect."""
    prims, alb, nrm = build(parts, size)
    for ch in prims.values():
        for c in ch:
            c['pos'] = (c['pos'] - V(origin[0], origin[1], -origin[2])) / scale
            if back:
                for k in ('pos', 'nrm', 'tan'):
                    c[k][:, [0, 2]] *= -1
            c['pos'] = c['pos'].astype('f4')
    g = Glb()
    g.j['nodes'] = [{'name': name, 'mesh': g.mesh(name, prims, mats, alb, nrm)}]
    g.j['scenes'][0]['nodes'] = [0]
    g.save(path)
    print('%s: %d triangles, %d KB' % (name, triangles(prims), os.path.getsize(path) // 1024), flush=True)


def hair(style, size):
    # Origin at the Head bone; the bone faces +z, so the mesh is turned to match.
    rigid(os.path.join(CHARS, 'hair_%s.glb' % style), 'Hair_' + style, H.STYLES[style](), HAIR_MATS, size // 2, (0, 1.596, 0), back=True)


def run(job):
    kind, name, size = job
    if kind == 'gear':
        import gear
        gear.build_one(name, size, rigid)
    else:
        {'hero': hero, 'hair': hair}[kind](name, size)


def main(argv):
    size = 2048
    if '--size' in argv:
        i = argv.index('--size')
        size = int(argv[i + 1])
        del argv[i:i + 2]
    import heroes
    jobs = []
    for n in heroes.HEROES:
        if not argv or n in argv:
            jobs.append(('hero', n, size))
    for s in H.STYLES:
        if not argv or 'hair' in argv or s in argv:
            jobs.append(('hair', s, size))
    if not argv or 'gear' in argv:
        import gear
        jobs += [('gear', n, size) for n in gear.GEAR]
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex:
        list(ex.map(run, jobs))


if __name__ == '__main__':
    main(sys.argv[1:])
