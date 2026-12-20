import re
import sys
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent.parent / "installer/RVFBody/42/media/scripts"
WEAPONS = ["Longsword", "Shortsword", "Dagger", "Glaive"]
LOOKS = ["Wood", "Dark"]


def block(text, kind, name):
    m = re.search(r"^    %s %s\n    \{\n.*?^    \}\n" % (kind, name), text, re.M | re.S)
    if not m:
        sys.exit("missing %s %s" % (kind, name))
    return m.group(0)


def main():
    source = (SCRIPTS / "rvfbody_elven_arms.txt").read_text()
    out = ["module RVFBody\n{\n    imports\n    {\n        Base\n    }\n"]
    for look in LOOKS:
        for w in WEAPONS:
            model = block(source, "model", "RVFElven" + w)
            model = model.replace("model RVFElven%s\n" % w, "model RVFElven%s%s\n" % (w, look))
            model = model.replace("texture = weapons/RVFElvenArms,", "texture = weapons/RVFElvenArms_%s," % look)
            item = block(source, "item", "Elven" + w)
            item = item.replace("item Elven%s\n" % w, "item Elven%s%s\n" % (w, look))
            item = item.replace("Icon = RVFBody_Elven%s," % w, "Icon = RVFBody_Elven%s%s," % (w, look))
            item = item.replace("WeaponSprite = RVFBody.RVFElven%s," % w, "WeaponSprite = RVFBody.RVFElven%s%s," % (w, look))
            out.append("\n" + model + "\n" + item)
    out.append("}\n")
    (SCRIPTS / "rvfbody_elven_lineages.txt").write_text("".join(out))


main()
