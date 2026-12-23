"""The PDA's vehicle plans, seen from above with the front to the right: own drawings, a fill and a line picture for each kind."""
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

W, H, SCALE = 320, 140, 3
OUT = Path(__file__).parents[2] / "mods/Careers/RVFHandheld/42/media/ui/RVFHandheld"

LIGHTS = '<path d="M{f} 38q8 2 9 12M{f} 102q8-2 9-12M{r} 36v14M{r} 90v14"/>'
MIRRORS = '<path d="M{m} 28l-5-9h9l3 9M{m} 112l-5 9h9l3-9"/>'

PLANS = {
    "car": {
        "body": "M34 32Q22 34 20 50Q17 70 20 90Q22 106 34 108L120 112L210 111L262 106Q292 101 297 84Q300 70 297 56Q292 39 262 34L210 29L120 28Z",
        "lines": '<path d="M212 40Q226 70 212 100L186 94Q194 70 186 46Z"/><path d="M80 42Q70 70 80 98L102 92Q96 70 102 48Z"/>'
                 '<path d="M102 48H186M102 92H186M106 36L186 40M106 104L186 100M146 28V40M146 100V112"/>'
                 '<path d="M212 40L290 50M212 100L290 90M80 42L30 46M80 98L30 94"/>' + LIGHTS.format(f=278, r=26) + MIRRORS.format(m=204)},
    "pickup": {
        "body": "M26 30Q19 31 18 40V100Q19 109 26 110H150L238 111L276 106Q299 101 301 84V56Q299 39 276 34L238 29L150 30Z",
        "lines": '<path d="M28 40H138V100H28Z"/><path d="M28 52H138M28 64H138M28 76H138M28 88H138" opacity=".45"/>'
                 '<path d="M236 41Q246 70 236 99L212 94Q218 70 212 46Z"/><path d="M150 44V96L160 92V48Z"/>'
                 '<path d="M160 48H212M160 92H212M186 30V42M186 98V110"/><path d="M236 41L294 50M236 99L294 90"/>'
                 + LIGHTS.format(f=283, r=23) + MIRRORS.format(m=228)},
    "van": {
        "body": "M24 26Q17 27 16 36V104Q17 113 24 114H232L282 109Q302 104 304 86V54Q302 36 282 31L232 26Z",
        "lines": '<path d="M262 38Q272 70 262 102L236 97Q243 70 236 43Z"/><path d="M26 36H226V104H26Z"/>'
                 '<path d="M66 36V104M106 36V104M146 36V104M186 36V104" opacity=".45"/><path d="M262 38L298 50M262 102L298 90M16 70H26"/>'
                 '<path d="M210 26V36M210 104V114"/>' + LIGHTS.format(f=286, r=21) + MIRRORS.format(m=252)},
    "trailer": {
        "body": "M22 28H236V112H22Z",
        "lines": '<path d="M32 38H226V102H32Z"/><path d="M71 38V102M110 38V102M149 38V102M188 38V102" opacity=".45"/>'
                 '<path d="M236 44L292 68V72L236 96M292 66h12v8h-12z"/><path d="M24 34v14M24 92v14"/>'},
}


def shoot(svg, chromium, folder, target):
    html, shot = Path(folder, "plan.html"), Path(folder, "plan.png")
    html.write_text(f'<body style="margin:0"><svg width="{W * SCALE}" height="{H * SCALE}" viewBox="0 0 {W} {H}">{svg}</svg>')
    subprocess.run([chromium, "--headless", "--no-sandbox", "--hide-scrollbars", "--force-device-scale-factor=1", "--default-background-color=00000000",
                    f"--window-size={W * SCALE},{H * SCALE}", f"--screenshot={shot}", html.as_uri()], check=True, capture_output=True)
    picture = Image.new("RGBA", (W * SCALE, H * SCALE), "white")
    picture.putalpha(Image.open(shot).convert("RGBA").getchannel("A"))
    picture.save(OUT / target)


with tempfile.TemporaryDirectory() as scratch:
    for name, plan in PLANS.items():
        shoot(f'<path d="{plan["body"]}" fill="#fff"/>', sys.argv[1], scratch, f"plan-{name}-fill.png")
        shoot(f'<g fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round"><path d="{plan["body"]}" stroke-width="2.4"/>'
              f'{plan["lines"]}</g>', sys.argv[1], scratch, f"plan-{name}-lines.png")
