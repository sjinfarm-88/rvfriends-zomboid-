"""Writes the items, recipes, clothing files, names and tooltips of RVF Kingdoms from the tables below."""
import json
import uuid
from pathlib import Path

MOD = Path(__file__).resolve().parent.parent / "mods/Body/RVFKingdoms/42"
MEDIA = MOD / "media"
SIDES = {"Left": ("L", "Right"), "Right": ("R", "Left")}

SETS = {
    "Soldier": dict(name="Citadel Soldier", skirt="Kilt", about="Fluted steel of a walled city's garrison, a winged tower on the breast."),
    "Guard": dict(name="Citadel Guard", skirt="Robe", cape=True, about="Black and silver of the watch before a king's hall: tower, laurel and seven stars.",
                  Helm=dict(text="Tall winged helm with a dark veil over nose and mouth. Covers the head and neck; the eyes stay free.")),
}

METAL = dict(BreakSound="ArmourBreakMetal", BulletHitArmourSound="ArmourFirearmHitMetal", WeaponHitArmourSound="ArmourMeleeHitMetal",
             Tags="base:ignorezombiedensity;base:hasmetal")
MAILED = dict(BreakSound="ArmourBreakChainmail", BulletHitArmourSound="ArmourFirearmHitChainmail", WeaponHitArmourSound="ArmourMeleeHitChainmail",
              Tags="base:ignorezombiedensity")

SEWN = dict(FabricType="Cotton", Tags="base:ignorezombiedensity")

PIECES = dict(
    Helm=dict(name="Helm", bone="Bip01_Head", location="base:fullhat", blood="FullHelmet;Neck", hat=True, one_mesh=True, floor=False,
              text="Covers the head and neck; the face stays open, so you still see and hear well.",
              stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=20, CombatSpeedModifier=0.97, ChanceToFall=0, Insulation=0.45, WaterResistance=0.8,
                         WindResistance=0.3, VisionModifier=0.8, HearingModifier=0.8, DiscomfortModifier=0.15, Weight=1.6),
              skill=7, sheets=4, straps=1, buckles=1, time=1200),
    Gorget=dict(name="Gorget", location="base:gorget", blood="Neck", one_mesh=True, text="Guards the throat, under the breastplate's edge.",
                stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=15, Insulation=0.3, WindResistance=0.5, DiscomfortModifier=0.1, Weight=0.8),
                skill=6, sheets=2, straps=1, buckles=1, time=700),
    Cuirass=dict(name="Cuirass", location="base:cuirass", blood="ShirtNoSleeves", text="Breast and back plate with hip lames, worn over mail. A jacket goes under it.",
                 stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=20, CombatSpeedModifier=0.96, RunSpeedModifier=0.93, WindResistance=0.7,
                            DiscomfortModifier=0.15, Weight=3.4),
                 skill=8, sheets=9, straps=6, buckles=4, time=2400),
    Pauldron=dict(name="Pauldron", sided="Shoulder", location="base:shoulderpad{side}", blood="UpperArm_{s}", text="Shoulder guard of overlapping lames. Forge one for each shoulder.",
                  stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=20, CombatSpeedModifier=0.98, DiscomfortModifier=0.08, Weight=1.3),
                  skill=7, sheets=2, straps=2, buckles=1, time=700),
    Vambrace=dict(name="Vambrace", sided="Forearm", bone="Bip01_{s}_Forearm", location="base:forearm_{side}", blood="ForeArm_{s}",
                  text="Forearm guard with an elbow cup. Forge one for each arm.",
                  stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=20, CombatSpeedModifier=0.992, Insulation=0.25, WindResistance=0.3, DiscomfortModifier=0.04, Weight=0.7),
                  skill=7, sheets=2, straps=2, buckles=2, time=700),
    Gauntlets=dict(name="Gauntlets", location="base:hands", blood="Hands", one_mesh=True, masks=(4, 6), text="Leather gloves under steel plates, fingers too.",
                   stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=15, CombatSpeedModifier=0.985, Insulation=0.35, WindResistance=0.4, Weight=0.9),
                   skill=8, sheets=2, straps=4, buckles=2, time=900),
    Cuisse=dict(name="Cuisse", sided="Thigh", bone="Bip01_{s}_Thigh", location="base:thigh_{side}", blood="UpperLeg_{s}", text="Thigh plate. Forge one for each leg.",
                stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=20, RunSpeedModifier=0.975, Insulation=0.2, DiscomfortModifier=0.05, Weight=0.9),
                skill=7, sheets=2, straps=2, buckles=2, time=700),
    Greave=dict(name="Greave", sided="Shin", bone="Bip01_{s}_Calf", location="base:calf_{side}", blood="LowerLeg_{s}", text="Shin guard with a knee cup, strapped behind the calf. Forge one for each leg.",
                stats=dict(BiteDefense=85, ScratchDefense=95, BulletDefense=15, RunSpeedModifier=0.965, Insulation=0.2, DiscomfortModifier=0.05, Weight=0.9),
                skill=7, sheets=3, straps=2, buckles=2, time=800),
    Boots=dict(name="Sabatons", location="base:shoes", blood="Shoes", one_mesh=True, masks=(8, 10), text="Leather boots under steel lames. A stomp with them counts.",
               stats=dict(BiteDefense=100, ScratchDefense=100, BulletDefense=15, RunSpeedModifier=0.97, StompPower=2.8, Insulation=0.6, WaterResistance=0.6, WindResistance=0.8,
                          RemoveOnBroken="false", Weight=1.7), condition=30, wear=20,
               skill=7, sheets=2, straps=6, buckles=2, time=1000),
    Mail=dict(name="Mail Shirt", kind=MAILED, location="rvfkingdoms:mail", blood="Jumper;Groin", masks=(12, 13, 14, 3, 5), masked=True, wear=None,
              text="Steel rings from the neck to the wrist and thigh. Goes over a shirt or sweater, under a jacket or a breastplate.",
              stats=dict(BiteDefense=75, ScratchDefense=100, BulletDefense=15, CombatSpeedModifier=0.97, RunSpeedModifier=0.97, DiscomfortModifier=0.12, Insulation=0.1, Weight=4.5),
              skill=6, wire=5, straps=3, buckles=0, time=3600),
    Kilt=dict(name="Mail Skirt", kind=MAILED, location="rvfkingdoms:kilt", blood="Groin;UpperLegs", one_mesh=True, masks=(11, 15), wear=None,
              text="A mail skirt over heavy cloth, from the hips to the knee, under the hip lames of a cuirass.",
              stats=dict(BiteDefense=40, ScratchDefense=70, BulletDefense=5, RunSpeedModifier=0.97, Insulation=0.25, WindResistance=0.25, Weight=1.6),
              skill=5, wire=2, straps=2, buckles=1, cloth=2, time=1800),
    Robe=dict(name="Surcoat", kind=SEWN, location="rvfkingdoms:kilt", blood="Trousers", one_mesh=True, masks=(11, 15), wear=None,
              text="Heavy embroidered cloth from the waist to the shin, slit at the front and sides for walking. Goes under the cuirass.",
              stats=dict(BiteDefense=10, ScratchDefense=25, RunSpeedModifier=0.97, Insulation=0.4, WindResistance=0.35, Weight=1.2),
              sew=5, rolls=3, time=500),
    Cape=dict(name="Cape", kind=SEWN, location="rvfkingdoms:cape", blood="Jumper", wear=None,
              text="Long lined cape, pinned on the shoulders with two clasps. Hangs over the shoulder plates and the back.",
              stats=dict(ScratchDefense=10, Insulation=0.4, WindResistance=0.6, WaterResistance=0.4, Weight=1.0),
              sew=4, rolls=3, time=400),
)


def guid(name):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, "rvfkingdoms/clothing/" + name))


def sides(p):
    return list(SIDES) if "sided" in p else [None]


def fill(text, side):
    return text.format(s=SIDES[side][0], side=side.lower()) if side else text


def script_block(kind, name, rows, sep=" = "):
    return "    %s %s\n    {\n%s    }\n" % (kind, name, "".join("        %s%s%s,\n" % (k, sep, v) for k, v in rows))


def clothing_xml(key, piece, p, side):
    mesh = "RVF%s%s%s" % (key, piece, "_" + SIDES[side][0] if side else "")
    static = "bone" in p
    rows = []

    def models(tags, end):
        for who, tag in zip(("Bob", "Kate"), tags):
            rows.append((tag, "media\\models_X\\%s\\Clothes\\%s_%s%s.x" % ("Static" if static else "Skinned", who, mesh, end)))
    models(("m_MaleModel", "m_FemaleModel"), "")
    if not p.get("one_mesh"):
        models(("m_AltMaleModel", "m_AltFemaleModel"), "_ALT")
    rows += [("m_GUID", guid(key + piece + (side or ""))), ("m_Static", str(static).lower()), ("m_AllowRandomHue", "false"), ("m_AllowRandomTint", "false"),
             ("m_AttachBone", fill(p.get("bone", ""), side))]
    if p.get("hat"):
        rows.append(("m_HatCategory", "default"))
    rows += [("m_Masks", m) for m in p.get("masks", ())]
    if not p.get("masked"):
        rows.append(("m_MasksFolder", "none"))
    rows.append(("textureChoices", ("clothes\\rvfkingdoms\\rvf%s%s" % (key, piece)).lower()))
    return '<?xml version="1.0" encoding="utf-8"?>\n<clothingItem>\n%s</clothingItem>\n' % "".join("\t<%s>%s</%s>\n" % (t, v, t) for t, v in rows)


def item(key, piece, p, side):
    rows = [("DisplayCategory", "Clothing" if "sew" in p else "ProtectiveGear"), ("ItemType", "base:clothing"), ("CanHaveHoles", "false")]
    if p.get("wear", 6):
        rows += [("ConditionMax", p.get("condition", 8)), ("ConditionLowerChanceOneIn", p.get("wear", 6))]
    rows += p.get("kind", METAL).items()
    rows += [("Icon", "RVFKingdoms_" + key + piece), ("Tooltip", "Tooltip_RVFKingdoms_" + key + piece), ("BodyLocation", fill(p["location"], side)),
             ("BloodLocation", fill(p["blood"], side)), ("ClothingItem", "RVFKingdoms_" + key + piece + (side or ""))]
    if p.get("floor", True):
        rows.append(("WorldStaticModel", "RVFKingdoms.RVF%s%s%s_Ground" % (key, piece, "_" + SIDES[side][0] if side else "")))
    if side:
        other = SIDES[side][1]
        rows += [("ClothingExtraSubmenu", side + p["sided"]), ("ClothingItemExtra", "RVFKingdoms." + key + piece + other), ("ClothingItemExtraOption", other + p["sided"])]
    rows += p["stats"].items()
    rows.append(("Researchablerecipes", recipe_name(key, piece, p)))
    return script_block("item", key + piece + (side or ""), rows)


def recipe_name(key, piece, p):
    return "RVFKingdoms_%s%s%s" % ("Sew" if "sew" in p else "Forge", key, piece)


def recipe(key, piece, p):
    if "sew" in p:
        rows = [("time", p["time"]), ("NeedToBeLearn", "true"), ("SkillRequired", "Tailoring:%d" % p["sew"]), ("timedAction", "SewingCloth"), ("xpAward", "Tailoring:%d" % (p["time"] // 12)),
                ("AllowBatchCraft", "false"), ("Tags", "AnySurfaceCraft"), ("category", "Tailoring"), ("AutoLearnAll", "Tailoring:%d" % (p["sew"] + 2))]
        return written(key, piece, p, rows, ["item 1 tags[base:scissors] mode:keep flags[SharpnessCheck;IsNotDull],", "item 1 tags[base:sewingneedle] mode:keep flags[MayDegradeLight],",
                                             "item %d [Base.FabricRoll_Cotton]," % p["rolls"], "item 3 tags[base:thread],"])
    used = [("tags[base:charcoal]", 3 + 2 * p["sheets"] if "sheets" in p else 4)]
    used += [("[Base.%s]%s" % (t, end), p[k]) for k, t, end in (("sheets", "SmallSheetMetal", ""), ("wire", "Wire", " mode:destroy flags[IsFull;ItemCount]"), ("cloth", "Sheet", ""), ("straps", "LeatherStrips", " mode:destroy"),
                                                               ("buckles", "Buckle", "")) if p.get(k)]
    keep = ["tags[base:ballpeenhammer] mode:keep flags[Prop1;MayDegradeLight]", "tags[base:metalworkingpliers;base:tongs] mode:keep flags[Prop2;MayDegradeLight]",
            "tags[base:sewingneedle] mode:keep flags[MayDegradeLight]", "tags[base:awl] mode:keep flags[MayDegradeLight]", "tags[base:heavythread]"]
    lines = ["item %d %s," % (n, t) for t, n in used] + ["item 1 %s," % t for t in keep]
    rows = [("time", p["time"]), ("NeedToBeLearn", "true"), ("SkillRequired", "Blacksmith:%d;Tailoring:3" % p["skill"]), ("timedAction", "HammerMetalStanding"),
            ("xpAward", "Blacksmith:%d;Tailoring:10" % (p["time"] // 30)), ("Tags", "Forge"), ("category", "Armor"), ("AutoLearnAll", "Blacksmith:%d" % min(p["skill"] + 1, 10))]
    return written(key, piece, p, rows, lines)


def written(key, piece, p, rows, lines):
    head = script_block("craftRecipe", recipe_name(key, piece, p), rows)[:-len("    }\n")]
    block = lambda name, rows: "        %s\n        {\n%s        }\n" % (name, "".join("            %s\n" % r for r in rows))
    return head + block("inputs", lines) + block("outputs", ["item 1 RVFKingdoms.%s," % (key + piece + (sides(p)[0] or ""))]) + "    }\n"


def main():
    names, tips, recipes, table = {}, {}, {}, []
    (MEDIA / "clothing/clothingItems").mkdir(parents=True, exist_ok=True)
    (MEDIA / "scripts").mkdir(parents=True, exist_ok=True)
    translate = MEDIA / "lua/shared/Translate/EN"
    translate.mkdir(parents=True, exist_ok=True)
    floor = []
    for key, s in SETS.items():
        blocks = []
        for piece in [q for q in PIECES if q not in ("Kilt", "Robe", "Cape")] + [s["skirt"]] + ["Cape"] * s.get("cape", False):
            p = {**PIECES[piece], **s.get(piece, {})}
            whole = s["name"] + " " + p["name"]
            blocks.append(recipe(key, piece, p))
            recipes[recipe_name(key, piece, p)] = ("Sew " if "sew" in p else "Forge ") + whole
            tips["Tooltip_RVFKingdoms_" + key + piece] = s["about"] + "<br>" + p["text"]
            for side in sides(p):
                full = key + piece + (side or "")
                blocks.append(item(key, piece, p, side))
                names["RVFKingdoms." + full] = whole + (", " + side if side else "")
                (MEDIA / "clothing/clothingItems" / ("RVFKingdoms_%s.xml" % full)).write_text(clothing_xml(key, piece, p, side), newline="\r\n")
                table.append("RVFKingdoms_" + full)
                if p.get("floor", True):
                    m = "RVF%s%s%s_Ground" % (key, piece, "_" + SIDES[side][0] if side else "")
                    floor.append(script_block("model", m, [("mesh", "WorldItems/Clothing/" + m)]))
        (MEDIA / ("scripts/rvfkingdoms_%s.txt" % key.lower())).write_text("module RVFKingdoms\n{\n    imports\n    {\n        Base\n    }\n\n" + "\n".join(blocks) + "}\n")
    (MEDIA / "scripts/rvfkingdoms_floor.txt").write_text("module RVFKingdoms\n{\n" + "\n".join(floor) + "}\n")
    (MEDIA / "fileGuidTable.xml").write_text('<?xml version="1.0" encoding="utf-8"?>\n<fileGuidTable>\n' + "".join(
        "    <files>\n        <path>media/clothing/clothingItems/%s.xml</path>\n        <guid>%s</guid>\n    </files>\n" % (n, guid(n[len("RVFKingdoms_"):])) for n in sorted(table)) + "</fileGuidTable>\n")
    for file, text in (("ItemName", names), ("Tooltip", tips), ("Recipes", recipes)):
        (translate / (file + ".json")).write_text(json.dumps(text, indent=2) + "\n")


main()
