import re
import uuid
from pathlib import Path

from rvfbody_tables import sorted_table

MEDIA = Path(__file__).resolve().parent.parent / "mods/Body/RVFBody/42/media"
LOOKS = {"": "", "Wood": "_Wood", "Dark": "_Dark"}
SIDES = {"Left": ("L", "Right"), "Right": ("R", "Left")}
COMMON = """        DisplayCategory = ProtectiveGear,
        ItemType = base:clothing,
        CanHaveHoles = false,
        ConditionMax = {condition},
        ConditionLowerChanceOneIn = {wear},
        BreakSound = ArmourBreakMetal,
        BulletHitArmourSound = ArmourFirearmHitMetal,
        WeaponHitArmourSound = ArmourMeleeHitMetal,
        Tags = base:ignorezombiedensity;base:hasmetal,
"""

PIECES = [
    dict(name="Cuirass", mesh="Skinned", location="base:cuirass", blood="ShirtNoSleeves", stats=dict(
        BiteDefense=85, ScratchDefense=95, BulletDefense=20, CombatSpeedModifier=0.97, RunSpeedModifier=0.95,
        WindResistance=0.6, DiscomfortModifier=0.12, Weight=2.2), skill=6, ingots=3, straps=2, buckles=2),
    dict(name="Helm", mesh="Static", bone="Bip01_Head", location="base:fullhat", blood="FullHelmet;Neck", stats=dict(
        BiteDefense=100, ScratchDefense=100, BulletDefense=20, CombatSpeedModifier=0.98, ChanceToFall=0, Insulation=0.4,
        WaterResistance=0.8, WindResistance=0.3, VisionModifier=0.85, HearingModifier=0.85, DiscomfortModifier=0.1, Weight=1.0),
        skill=6, ingots=2, straps=1, buckles=1, hat=True, mesh_per_look=True),
    dict(name="Pauldron", sided="shoulderpad", mesh="Skinned", location="base:shoulderpad{side_l}", blood="UpperArm_{s}",
         option="{Side}Shoulder", stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=20, CombatSpeedModifier=0.99,
                                             DiscomfortModifier=0.05, Weight=0.9), skill=5, ingots=1, straps=1, buckles=1),
    dict(name="Vambrace", sided="forearm", mesh="Static", bone="Bip01_{s}_Forearm", location="base:forearm_{side_l}",
         blood="ForeArm_{s}", option="{Side}Forearm", stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=20,
                                                                CombatSpeedModifier=0.995, Insulation=0.2, DiscomfortModifier=0.03, Weight=0.4),
         skill=5, ingots=1, straps=1, buckles=1),
    dict(name="Cuisse", sided="thigh", mesh="Static", bone="Bip01_{s}_Thigh", location="base:thigh_{side_l}", blood="UpperLeg_{s}",
         option="{Side}Thigh", stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=20, RunSpeedModifier=0.98,
                                          Insulation=0.2, DiscomfortModifier=0.03, Weight=0.5), skill=6, ingots=1, straps=1, buckles=1),
    dict(name="Greave", sided="calf", mesh="Static", bone="Bip01_{s}_Calf", location="base:calf_{side_l}", blood="LowerLeg_{s}",
         option="{Side}Shin", stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=15, RunSpeedModifier=0.97,
                                         Insulation=0.2, DiscomfortModifier=0.03, Weight=0.5), skill=5, ingots=1, straps=1, buckles=1),
    dict(name="Boots", mesh="Skinned", location="base:shoes", blood="Shoes", stats=dict(
        BiteDefense=100, ScratchDefense=100, BulletDefense=15, RunSpeedModifier=0.98, StompPower=2.5, Insulation=0.6,
        WaterResistance=0.6, WindResistance=0.8, RemoveOnBroken="false", Weight=1.0), condition=30, wear=20,
        skill=4, ingots=2, straps=4, buckles=2, one_mesh=True, masks=(8, 10)),
    dict(name="Gauntlets", mesh="Skinned", location="base:hands", blood="Hands", stats=dict(
        BiteDefense=85, ScratchDefense=95, BulletDefense=15, CombatSpeedModifier=0.99, Insulation=0.25, WindResistance=0.3,
        Weight=0.7), skill=6, ingots=2, straps=3, buckles=2, one_mesh=True, masks=(4, 6)),
    dict(name="Gorget", mesh="Skinned", location="base:gorget", blood="Neck", stats=dict(
        BiteDefense=100, ScratchDefense=100, BulletDefense=15, Insulation=0.2, WindResistance=0.4, Weight=0.6),
        skill=5, ingots=1, straps=1, buckles=1, one_mesh=True),
]


def guid(name):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, "rvfbody/clothing/" + name))


def variants(p):
    if "sided" not in p:
        yield "", None
    else:
        for side in SIDES:
            yield side, side


def fill(text, side):
    if side is None:
        return text
    s, _ = SIDES[side]
    return text.format(s=s, Side=side, side_l=side.lower())


def clothing_xml(p, side, look):
    s = SIDES[side][0] if side else None
    mesh = "RVFElven" + p["name"] + (look if p.get("mesh_per_look") else "") + ("_" + s if s else "")
    folder = "Static" if p["mesh"] == "Static" else "Skinned"
    lines = ['<?xml version="1.0" encoding="utf-8"?>', "<clothingItem>"]
    for who, tag in (("Bob", "m_MaleModel"), ("Kate", "m_FemaleModel")):
        lines.append("\t<%s>media\\models_X\\%s\\Clothes\\%s_%s.x</%s>" % (tag, folder, who, mesh, tag))
    if not (p.get("hat") or p.get("one_mesh")):
        for who, tag in (("Bob", "m_AltMaleModel"), ("Kate", "m_AltFemaleModel")):
            lines.append("\t<%s>media\\models_X\\%s\\Clothes\\%s_%s_ALT.x</%s>" % (tag, folder, who, mesh, tag))
    lines += ["\t<m_GUID>%s</m_GUID>" % guid(xml_name(p, side, look)),
              "\t<m_Static>%s</m_Static>" % ("true" if p["mesh"] == "Static" else "false"),
              "\t<m_AllowRandomHue>false</m_AllowRandomHue>", "\t<m_AllowRandomTint>false</m_AllowRandomTint>",
              "\t<m_AttachBone>%s</m_AttachBone>" % (fill(p["bone"], side) if p["mesh"] == "Static" else "")]
    if p.get("hat"):
        lines.append("\t<m_HatCategory>default</m_HatCategory>")
    lines += ["\t<m_Masks>%d</m_Masks>" % part for part in p.get("masks", ())]
    lines += ["\t<m_MasksFolder>none</m_MasksFolder>",
              "\t<textureChoices>clothes\\rvfelven\\rvfelven%s%s</textureChoices>" % (p["name"].lower(), LOOKS[look].lower()), "</clothingItem>", ""]
    return "\n".join(lines)


def item_type(p, side, look):
    return "Elven" + p["name"] + (side or "") + look


def xml_name(p, side, look):
    return "RVFBody_" + item_type(p, side, look)


def floor_model(piece):
    return "RVFElven%s_Ground" % piece


def write_floor_models():
    """The game draws a dropped helm from its worn model; every other piece needs one made to lie down.
    They name no texture, so the game uses the one of the piece itself."""
    out = ["module RVFBody\n{\n"]
    for mesh in sorted((MEDIA / "models_X/WorldItems/Clothing").glob("RVFElven*_Ground.x")):
        out.append("    model %s\n    {\n        mesh = WorldItems/Clothing/%s,\n    }\n\n" % (mesh.stem, mesh.stem))
    out[-1] = out[-1][:-1] + "}\n"
    (MEDIA / "scripts/rvfbody_elven_floor.txt").write_text("".join(out))


def item_block(p, side, look):
    t = item_type(p, side, look)
    out = ["    item %s" % t, "    {", COMMON.format(condition=p.get("condition", 8), wear=p.get("wear", 6)).rstrip("\n"),
           "        Icon = RVFBody_Elven%s%s," % (p["name"], look),
           "        Tooltip = Tooltip_RVFBody_Elven%s," % p["name"],
           "        BodyLocation = %s," % fill(p["location"], side),
           "        BloodLocation = %s," % fill(p["blood"], side),
           "        ClothingItem = %s," % xml_name(p, side, look)]
    if p["name"] != "Helm":
        out.append("        WorldStaticModel = RVFBody.%s," % floor_model(p["name"] + ("_" + side[0] if side else "")))
    if side:
        other = SIDES[side][1]
        out += ["        ClothingExtraSubmenu = %s," % fill(p["option"], side),
                "        ClothingItemExtra = RVFBody.%s," % item_type(p, other, look),
                "        ClothingItemExtraOption = %s," % fill(p["option"], other)]
    for k, v in p["stats"].items():
        out.append("        %s = %s," % (k, v))
    out.append("    }")
    return "\n".join(out) + "\n"


def recipe_block(p):
    first = next(variants(p))[0]
    out = ["    craftRecipe RVF_ForgeElven%s" % p["name"], "    {",
           "        OnCreate = RVFBody.onElvenForge,",
           "        time = %d," % (900 + 300 * p["ingots"]),
           "        SkillRequired = Blacksmith:%d," % p["skill"],
           "        NeedToBeLearn = true,",
           "        timedAction = HammerMetalStanding,",
           "        xpAward = Blacksmith:%d," % (60 + 40 * p["ingots"]),
           "        Tags = AdvancedForge,",
           "        category = Armor,",
           "        inputs", "        {",
           "            item %d tags[base:charcoal]," % (4 + 2 * p["ingots"]),
           "            item %d [RVFBody.MoonsteelIngot]," % p["ingots"],
           "            item %d [Base.LeatherStrips] mode:destroy," % p["straps"],
           "            item %d [Base.Buckle]," % p["buckles"],
           "            item 1 tags[base:ballpeenhammer] mode:keep flags[Prop1;MayDegradeLight],",
           "            item 1 tags[base:tongs] mode:keep flags[Prop2;MayDegradeLight],",
           "        }", "        outputs", "        {",
           "            item 1 RVFBody.%s," % item_type(p, first, ""), "        }", "    }"]
    return "\n".join(out) + "\n"


def main():
    script = ["module RVFBody\n{\n    imports\n    {\n        Base\n    }\n"]
    names = []
    for p in PIECES:
        script.append("\n" + recipe_block(p))
        for look in LOOKS:
            for side, _ in variants(p):
                script.append("\n" + item_block(p, side or None, look))
                xml = xml_name(p, side or None, look)
                (MEDIA / "clothing/clothingItems" / (xml + ".xml")).write_text(clothing_xml(p, side or None, look), newline="\r\n")
                names.append(xml)
    script.append("}\n")
    (MEDIA / "scripts/rvfbody_elven_plate.txt").write_text("".join(script))
    write_floor_models()
    table = MEDIA / "fileGuidTable.xml"
    text = table.read_text()
    text = re.sub(r"\s*<files>\s*<path>media/clothing/clothingItems/RVFBody_Elven(?:%s)[^<]*</path>\s*<guid>[^<]*</guid>\s*</files>" % "|".join(p["name"] for p in PIECES), "", text)
    entries = "".join("    <files>\n        <path>media/clothing/clothingItems/%s.xml</path>\n        <guid>%s</guid>\n    </files>\n" % (n, guid(n)) for n in names)
    text = text.replace("</fileGuidTable>", entries + "</fileGuidTable>")
    table.write_text(sorted_table(text))


main()
