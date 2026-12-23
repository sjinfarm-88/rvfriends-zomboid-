# Positions follow the eyelids and the mouth modelled on the game's head: below the mouth one row of the texture covers three
BASE_M = dict(eyeGap=5.0, eyeY=34.5, eyeW=2.55, eyeH=1.0, eyeTilt=0.15, lidCurve=0.8, lidHeavy=0.3, socket=0.55, cheek=0.5,
              noseW=2.1, noseY=42.0, mouthY=47.0, mouthW=3.3, lipUp=1.0, lipLo=0.7, cupid=1.0, chinW=1.0, lipTint=(0.80, 0.62, 0.60))
BASE_F = dict(eyeGap=4.95, eyeY=34.4, eyeW=2.6, eyeH=1.12, eyeTilt=0.25, lidCurve=0.75, lidHeavy=0.15, socket=0.5, cheek=0.55,
              noseW=1.7, noseY=41.8, mouthY=46.1, mouthW=3.2, lipUp=1.15, lipLo=0.8, cupid=1.0, chinW=0.85, lipTint=(0.86, 0.58, 0.58))

def v(base, **kw):
    d = dict(base); d.update(kw); return d

FACES = {
    'M': [
        ('Steady',  v(BASE_M)),
        ('Narrow',  v(BASE_M, eyeW=2.31, eyeH=0.78, eyeTilt=0.0, lidHeavy=0.55, noseW=1.8, mouthW=3.0, lipUp=0.74, lipLo=0.54)),
        ('Broad',   v(BASE_M, eyeGap=5.27, noseW=2.6, mouthW=3.9, lipUp=1.11, lipLo=0.81, chinW=1.25, cheek=0.7)),
        ('Hawk',    v(BASE_M, eyeTilt=0.45, noseW=1.8, noseY=42.5, socket=0.75, cheek=0.75, lipUp=0.74, lipLo=0.61)),
        ('Soft',    v(BASE_M, eyeH=1.17, lidHeavy=0.1, socket=0.35, cheek=0.3, noseW=2.2, lipUp=1.16, lipLo=0.84, chinW=0.9)),
        ('Hooded',  v(BASE_M, eyeH=0.87, lidHeavy=0.8, eyeTilt=-0.15, lidCurve=1.1, mouthW=3.6, lipUp=0.86)),
        ('Weathered', v(BASE_M, socket=0.85, cheek=0.85, eyeH=0.91, lidHeavy=0.45, noseW=2.3, lipUp=0.67, lipLo=0.57, chinW=1.15)),
        ('Youthful', v(BASE_M, eyeH=1.13, eyeW=2.46, socket=0.3, cheek=0.35, noseW=1.9, mouthW=3.1, lipUp=1.11, lipLo=0.78, chinW=0.85)),
    ],
    'F': [
        ('Steady',  v(BASE_F)),
        ('Almond',  v(BASE_F, eyeW=2.77, eyeH=0.95, eyeTilt=0.5, lidHeavy=0.25, noseW=1.6, lipUp=1.04, lipLo=0.74)),
        ('Round',   v(BASE_F, eyeH=1.29, eyeTilt=0.05, lidCurve=0.6, noseW=1.8, mouthW=3.0, lipUp=1.27, lipLo=0.86, chinW=0.8)),
        ('Strong',  v(BASE_F, eyeGap=5.22, noseW=2.1, mouthW=3.7, lipUp=1.04, lipLo=0.71, chinW=1.1, cheek=0.75, socket=0.65)),
        ('Hooded',  v(BASE_F, eyeH=0.95, lidHeavy=0.7, eyeTilt=0.0, lidCurve=1.1, lipUp=0.98)),
        ('Full',    v(BASE_F, mouthW=3.6, lipUp=1.50, lipLo=1.05, cupid=1.4, noseW=1.9)),
        ('Sharp',   v(BASE_F, eyeTilt=0.6, eyeW=2.69, eyeH=0.90, socket=0.7, cheek=0.85, noseW=1.5, mouthW=3.1, lipUp=0.92, lipLo=0.65, chinW=0.75)),
        ('Weathered', v(BASE_F, socket=0.8, cheek=0.7, eyeH=0.99, lidHeavy=0.4, lipUp=0.86, lipLo=0.62, chinW=0.95)),
    ],
}

BROWS = [
    ('Straight', dict(arch=0.3, peak=0.6, thickIn=1.2, thickOut=0.7, lift=1.6, tiltIn=0.0, **{'in': 0.3}, out=0.6, dense=0.95, seed=1)),
    ('Arched',   dict(arch=1.1, peak=0.62, thickIn=1.0, thickOut=0.55, lift=1.6, tiltIn=0.2, **{'in': 0.2}, out=0.7, dense=0.9, seed=2)),
    ('Thick',    dict(arch=0.5, peak=0.55, thickIn=1.7, thickOut=1.1, lift=1.4, tiltIn=0.1, **{'in': 0.5}, out=0.7, dense=1.0, seed=3)),
    ('Thin',     dict(arch=0.8, peak=0.6, thickIn=0.6, thickOut=0.4, lift=1.8, tiltIn=0.1, **{'in': 0.0}, out=0.6, dense=0.85, seed=4)),
    ('Soft',     dict(arch=0.6, peak=0.55, thickIn=1.1, thickOut=0.7, lift=1.7, tiltIn=0.0, **{'in': 0.2}, out=0.5, dense=0.6, seed=5)),
    ('Angry',    dict(arch=0.2, peak=0.5, thickIn=1.3, thickOut=0.8, lift=1.0, tiltIn=-0.9, **{'in': 0.3}, out=0.6, dense=0.95, seed=6)),
    ('Worried',  dict(arch=0.4, peak=0.3, thickIn=1.1, thickOut=0.6, lift=1.8, tiltIn=0.8, **{'in': 0.2}, out=0.4, dense=0.9, seed=7)),
    ('Bushy',    dict(arch=0.4, peak=0.5, thickIn=2.0, thickOut=1.4, lift=1.3, tiltIn=0.0, **{'in': 0.8}, out=1.0, dense=0.8, seed=8)),
    ('Groomed',  dict(arch=0.9, peak=0.7, thickIn=0.9, thickOut=0.5, lift=1.7, tiltIn=0.1, **{'in': 0.1}, out=0.8, dense=1.0, seed=9)),
    ('Sparse',   dict(arch=0.5, peak=0.6, thickIn=0.9, thickOut=0.5, lift=1.6, tiltIn=0.0, **{'in': 0.2}, out=0.4, dense=0.45, seed=10)),
]
