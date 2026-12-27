package rvfriends.roofeaves;

import viewpoint.packs.ModelPacks;
import viewpoint.packs.PackBind;
import zombie.iso.sprite.IsoSprite;

record Box(float west, float east, float north, float south, float bottom, float top) {

    boolean fillsItsSquare() {
        return east - west > 0.8f && south - north > 0.8f;
    }

    /** Forced by Viewpoint: a model has no bounds while it is still being read. */
    static Box of(IsoSprite sprite) {
        PackBind bind = sprite == null ? null : ModelPacks.bind(sprite);
        float[] b = bind == null ? null : bind.model.bounds();
        return b == null ? null : new Box(-b[3], -b[0], -b[5], -b[2], b[1], b[4]);
    }
}
