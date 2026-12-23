package rvfbodymodel;

import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import org.lwjgl.opengl.GL11;
import zombie.core.skinnedmodel.model.ModelInstanceTextureCreator;
import zombie.core.textures.Texture;

/** Vests, dresses, trousers and stockings are 256 pixels for the whole body and look saw-toothed on our finer skin, so we draw them larger first. Render thread only. */
public final class PaintedCloth {
    private static final int SIZE = 1024;
    private static final int LARGEST_COARSE = 512;
    /** Garments on one character that keep their picture for the next repaint, 4 MB each. */
    private static final int KEPT = 6;
    /** The game's flag for a picture that is drawn to. */
    private static final int DRAWN_TO = 16;
    private static final Pattern NOT_CLOTH = Pattern.compile("textures[/\\\\]Body|Jewellery|Tattoo|Face", Pattern.CASE_INSENSITIVE);
    private static final List<Texture> larger = new ArrayList<>();
    private static int used;
    private static boolean broken;

    private PaintedCloth() {
    }

    /** The picture to paint in place of the garment's own. The game reads it when the whole character is done, so each garment needs one to itself. */
    public static Texture cleaned(ModelInstanceTextureCreator creator, Object item, Texture picture) {
        if (broken || picture == null || !picture.isReady() || picture.getWidth() > LARGEST_COARSE || picture.getWidth() != picture.getHeight()
            || picture.getWidth() != picture.getWidthHW()) return picture;
        try {
            Stains.Garment garment = Stains.onOurSkin(creator, item);
            if (garment == null || NOT_CLOTH.matcher(garment.path()).find() || !StainPainter.ready()) return picture;
            if (used == larger.size()) larger.add(new Texture(SIZE, SIZE, DRAWN_TO));
            Texture clean = larger.get(used);
            StainPainter.lastError();
            StainPainter.cloth(picture.getID(), garment.skin(), clean.getID(), SIZE, garment.underCoat());
            int error = StainPainter.lastError();
            if (error != GL11.GL_NO_ERROR) throw new IllegalStateException("graphics error " + error);
            used++;
            return clean;
        } catch (IOException | ReflectiveOperationException | RuntimeException e) {
            broken = true;
            System.out.println("[RVFBodyModel] painted clothes keep the game's edges from now on: " + e);
            return picture;
        }
    }

    static void painted() {
        used = 0;
        while (larger.size() > KEPT) larger.removeLast().destroy();
    }
}
