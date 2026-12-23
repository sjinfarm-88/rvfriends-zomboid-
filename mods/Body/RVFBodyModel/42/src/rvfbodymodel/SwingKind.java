package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/** Which meshes swing, and how: one line per mesh in swing.txt. */
final class SwingKind {
    enum Cut {
        CLOAK(7, new int[] {0, 2, 4, 6, 8, 10}, 0.05, 0.4, 0, 1, Set.of("Bip01_Spine", "Bip01_Pelvis", "Bip01_Spine1", "Bip01_BackPack")),
        TAIL(3, new int[] {0, 2, 4, 6, 8}, 0.006, 0.8, 0.85, 1.06, Set.of(Garments.HEAD, "Bip01_Neck", "Bip01_Spine1", "Bip01_Spine")),
        PLAIT(3, new int[] {0, 2, 4, 6, 8}, 0.006, 0.5, 0.3, 1.06, TAIL.hangsOn),
        HAIR(7, new int[] {0, 1, 2, 4, 6, 8}, 0.03, 0.06, 0, 1, Set.of(Garments.HEAD, "Bip01_Neck", "Bip01_Spine1", "Bip01_Spine"));

        final int columns, rows;
        /** The rows of the grid that have bones, closer together where the piece bends most. */
        final int[] boneRows;
        final double fade, fold, bundle, reach;
        final Set<String> hangsOn;

        Cut(int columns, int[] boneRows, double fade, double fold, double bundle, double reach, Set<String> hangsOn) {
            this.columns = columns;
            this.boneRows = boneRows;
            rows = boneRows[boneRows.length - 1] + 1;
            this.fade = fade;
            this.fold = fold;
            this.bundle = bundle;
            this.reach = reach;
            this.hangsOn = hangsOn;
        }

        boolean isTail() {
            return this == TAIL || this == PLAIT;
        }
    }

    static final double EVERYTHING = -10;

    private static Map<String, SwingKind> byMesh;

    final Cut cut;
    /** In body units: hangs free below pin and further back than behind (the hair on the skull stays), with room for what is worn below. */
    final double pin, room, behind;

    private SwingKind(Cut cut, double pin, double room, double behind) {
        this.cut = cut;
        this.pin = pin;
        this.room = room;
        this.behind = behind;
    }

    static synchronized SwingKind of(String meshPath, String body) {
        if (byMesh == null) byMesh = read(new File(Garments.beside(body, "conform").getParentFile().getParentFile(), "swing.txt"));
        return byMesh.isEmpty() ? null : byMesh.get(name(meshPath));
    }

    static String name(String path) {
        String s = Garments.untag(path).toLowerCase(Locale.ROOT).replace('\\', '/');
        int bar = s.indexOf('|');
        if (bar >= 0) s = s.substring(0, bar);
        s = s.substring(s.lastIndexOf('/') + 1);
        return s.endsWith(".x") || s.endsWith(".fbx") || s.endsWith(".glb") ? s.substring(0, s.lastIndexOf('.')) : s;
    }

    static Map<String, SwingKind> read(File file) {
        Map<String, SwingKind> out = new HashMap<>();
        if (!file.isFile()) return out;
        try {
            List<String> lines = Files.readAllLines(file.toPath(), StandardCharsets.UTF_8);
            for (String line : lines) {
                String[] w = line.trim().split("\\s+");
                if (w.length < 4 || w[0].startsWith("#")) continue;
                out.put(w[0].toLowerCase(Locale.ROOT), new SwingKind(Cut.valueOf(w[1].toUpperCase(Locale.ROOT)), Double.parseDouble(w[2]), Double.parseDouble(w[3]), w.length > 4 ? Double.parseDouble(w[4]) : EVERYTHING));
            }
        } catch (IOException | RuntimeException e) {
            System.out.println("[RVFBodyModel] nothing swings, swing.txt cannot be read: " + e);
            out.clear();
        }
        return out;
    }
}
