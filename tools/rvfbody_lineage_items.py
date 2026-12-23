import re
import sys
import uuid
from pathlib import Path

from rvfbody_tables import sorted_table

MEDIA = Path(__file__).resolve().parent.parent / "mods/Body/RVFBody/42/media"
SCRIPTS = MEDIA / "scripts"
CLOTHING = ["ElvenMail", "ElvenCloak", "ElvenCloakHood", "ElvenRobe"]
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
            model = model.replace("texture = weapons/RVFElven%s," % w, "texture = weapons/RVFElven%s_%s," % (w, look))
            item = block(source, "item", "Elven" + w)
            item = item.replace("item Elven%s\n" % w, "item Elven%s%s\n" % (w, look))
            item = item.replace("Icon = RVFBody_Elven%s," % w, "Icon = RVFBody_Elven%s%s," % (w, look))
            item = item.replace("WeaponSprite = RVFBody.RVFElven%s," % w, "WeaponSprite = RVFBody.RVFElven%s%s," % (w, look))
            out.append("\n" + model + "\n" + item)
    armour = (SCRIPTS / "rvfbody_elven_armour.txt").read_text()
    guids = []
    for c in CLOTHING:
        base = (MEDIA / "clothing/clothingItems" / ("RVFBody_%s.xml" % c)).read_text()
        guids.append(("RVFBody_" + c, re.search(r"<m_GUID>([^<]*)</m_GUID>", base).group(1)))
    for look in LOOKS:
        for c in CLOTHING:
            item = block(armour, "item", c)
            for other in CLOTHING:
                item = item.replace("RVFBody.%s," % other, "RVFBody.%s%s," % (other, look))
            item = item.replace("item %s\n" % c, "item %s%s\n" % (c, look))
            item = re.sub(r"Icon = (RVFBody_\w+),", r"Icon = \1%s," % look, item)
            item = item.replace("ClothingItem = RVFBody_%s," % c, "ClothingItem = RVFBody_%s%s," % (c, look))
            out.append("\n" + item)
            name = "RVFBody_%s%s" % (c, look)
            xml = (MEDIA / "clothing/clothingItems" / ("RVFBody_%s.xml" % c)).read_text()
            g = str(uuid.uuid5(uuid.NAMESPACE_URL, "rvfbody/clothing/" + name))
            xml = re.sub(r"<m_GUID>[^<]*</m_GUID>", "<m_GUID>%s</m_GUID>" % g, xml)
            xml = re.sub(r"(<textureChoices>[^<]*)(</textureChoices>)", r"\1_%s\2" % look.lower(), xml)
            (MEDIA / "clothing/clothingItems" / (name + ".xml")).write_text(xml)
            guids.append((name, g))
    out.append("}\n")
    (SCRIPTS / "rvfbody_elven_lineages.txt").write_text("".join(out))
    table = MEDIA / "fileGuidTable.xml"
    text = table.read_text()
    for name, g in guids:
        text = re.sub(r"\s*<files>\s*<path>media/clothing/clothingItems/%s.xml</path>\s*<guid>[^<]*</guid>\s*</files>" % name, "", text)
        text = text.replace("</fileGuidTable>", "    <files>\n        <path>media/clothing/clothingItems/%s.xml</path>\n        <guid>%s</guid>\n    </files>\n</fileGuidTable>" % (name, g))
    table.write_text(sorted_table(text))
    write_heirloom_inputs(source)
    write_light_stages(source)


def write_light_stages(source):
    """One model per lit star: the same blade, with that many stars on the bright half of its texture."""
    out = ["module RVFBody\n{\n    imports\n    {\n        Base\n    }\n"]
    for w in WEAPONS:
        mesh = "rvfelven" + w.lower()
        stars = len(list((MEDIA / "models_X/weapons").glob(mesh + "_*.x")))
        for look in [""] + LOOKS:
            for lit in range(1, stars + 1):
                model = block(source, "model", "RVFElven" + w)
                model = model.replace("model RVFElven%s\n" % w, "model RVFElven%s%s_%d\n" % (w, look, lit))
                model = model.replace("mesh = weapons/%s," % mesh, "mesh = weapons/%s_%d," % (mesh, lit))
                if look:
                    model = model.replace("texture = weapons/RVFElven%s," % w, "texture = weapons/RVFElven%s_%s," % (w, look))
                out.append("\n" + model)
    out.append("}\n")
    (SCRIPTS / "rvfbody_elven_light.txt").write_text("".join(out))


def write_heirloom_inputs(source):
    """Every piece that can be forged with a grade can be tempered into an heirloom."""
    plate = re.findall(r"^    item (Elven\w+)\n", (SCRIPTS / "rvfbody_elven_plate.txt").read_text(), re.M)
    pieces = ["Elven%s%s" % (w, look) for look in [""] + LOOKS for w in WEAPONS]
    pieces += ["ElvenMail%s" % look for look in [""] + LOOKS] + plate
    line = "            item 1 [%s] mode:keep,\n" % ";".join("RVFBody." + p for p in pieces)
    recipe = block(source, "craftRecipe", "RVF_TemperHeirloom")
    first = re.search(r"            item 1 \[[^\]]*\] mode:keep,\n", recipe).group(0)
    (SCRIPTS / "rvfbody_elven_arms.txt").write_text(source.replace(recipe, recipe.replace(first, line)))


main()
