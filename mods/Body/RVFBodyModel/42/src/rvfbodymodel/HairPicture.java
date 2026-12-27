package rvfbodymodel;

import java.io.File;
import java.nio.ByteBuffer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import zombie.core.textures.ImageData;

/** All our hairstyles wear one picture of strands. A style's own file is only its painted scalp, laid over the lowest rows of that picture while the game loads it. */
public final class HairPicture {
    private static final Pattern SCALP = Pattern.compile("(.*[/\\\\]RVFHair[/\\\\]Hair)_(?!n\\.)\\w+\\.png");

    private HairPicture() {
    }

    /** The strands with this style's scalp, in place of the scalp the game has just loaded. */
    public static Object whole(String path, Object loaded) {
        Matcher name = path == null || !(loaded instanceof ImageData) ? null : SCALP.matcher(path);
        if (name == null || !name.matches()) return loaded;
        ImageData scalp = (ImageData) loaded;
        try {
            ImageData strands = Tones.read(new File(name.group(1) + ".png"));
            if (strands.getWidth() != scalp.getWidth()) throw new IllegalStateException("the scalp is " + scalp.getWidth() + " wide, the strands " + strands.getWidth());
            lay(scalp, strands);
            scalp.dispose();
            return strands;
        } catch (Exception e) {
            System.out.println("[RVFBodyModel] " + path + " stays without its strands: " + e);
            return loaded;
        }
    }

    private static void lay(ImageData scalp, ImageData strands) {
        ByteBuffer from = scalp.getData().getBuffer(), to = strands.getData().getBuffer();
        byte[] row = new byte[scalp.getWidth() * 4];
        int top = strands.getHeight() - scalp.getHeight();
        for (int y = 0; y < scalp.getHeight(); y++) {
            from.get(y * scalp.getWidthHW() * 4, row);
            to.put((top + y) * strands.getWidthHW() * 4, row);
        }
    }
}
