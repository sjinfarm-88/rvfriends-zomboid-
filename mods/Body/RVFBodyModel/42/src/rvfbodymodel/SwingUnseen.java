package rvfbodymodel;

import org.lwjgl.util.vector.Matrix4f;
import viewpoint.render.ModelDraws;
import zombie.core.skinnedmodel.animation.AnimationPlayer;
import zombie.core.skinnedmodel.model.SkinningData;

public final class SwingUnseen {
    private SwingUnseen() {
    }

    public static void hide(ModelDraws draws, int palette, SkinningData mesh, AnimationPlayer skeleton) {
        int hair = skeleton == null ? 0 : Swinging.hairBones(mesh), head = hair == 0 ? -1 : skeleton.getSkinningBoneIndex(Garments.HEAD, -1);
        if (head < 0) return;
        Matrix4f at = skeleton.getModelTransformAt(head);
        for (int k = 0, first = SwingPiece.firstBone(mesh); k < hair; k++) draws.collapse(palette + first + k, at.m03, at.m13, at.m23);
    }
}
