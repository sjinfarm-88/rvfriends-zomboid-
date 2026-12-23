package rvfbodymodel;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/** Draws armour in towards our body, which is thinner than the game's. One rule for all pieces keeps the layers in order; snug.txt says which. */
final class Snug {
    private static final float MM = 1f / 1840, HIP = 0.44f, WAIST = 0.56f, REACH = 0.16f, BLUNT = 0.004f;
    private static final int K = 32;
    private static final double LEAST_ALIKE = 0.05;
    private static Map<String, Snug> byMesh;

    private final double keep, share, room, forward;

    Snug(double keep, double share, double room, double forward) {
        this.keep = keep * MM;
        this.share = share;
        this.room = room * MM;
        this.forward = forward * MM;
    }

    static synchronized Snug of(String meshPath, String body) {
        if (byMesh == null) byMesh = read(new File(Garments.beside(body, "conform").getParentFile().getParentFile(), "snug.txt"));
        return byMesh.isEmpty() ? null : byMesh.get(SwingKind.name(meshPath));
    }

    static Map<String, Snug> read(File file) {
        Map<String, Snug> out = new HashMap<>();
        if (!file.isFile()) return out;
        try {
            for (String line : Files.readAllLines(file.toPath(), StandardCharsets.UTF_8)) {
                String[] w = line.trim().split("\\s+");
                if (w.length < 5 || w[0].startsWith("#")) continue;
                out.put(w[0].toLowerCase(Locale.ROOT), new Snug(Double.parseDouble(w[1]), Double.parseDouble(w[2]), Double.parseDouble(w[3]), Double.parseDouble(w[4])));
            }
        } catch (IOException | RuntimeException e) {
            System.out.println("[RVFBodyModel] no armour is drawn in, snug.txt cannot be read: " + e);
            out.clear();
        }
        return out;
    }

    /** g: the garment on our body in the bind pose, moved in place. False when out of time. */
    boolean draw(Garments.Body body, float[] p, float[] g, boolean[] ok, float[] profile, float[] carried, Neighbours neighbours, long deadline) {
        int nb = body.bones.length, head = body.indexOf(Garments.HEAD);
        boolean[] lower = new boolean[nb];
        for (int b = 0; b < nb; b++) lower[b] = body.bones[b].contains("Forearm") || body.bones[b].contains("Hand") || body.bones[b].contains("Finger");
        int[] idx = new int[K];
        float[] dist = new float[K], pull = new float[g.length];
        double[] c = new double[3];
        for (int v = 0; v < ok.length; v++) {
            if ((v & 255) == 0 && WorkClock.now() > deadline) return false;
            float much = ok[v] ? smooth((g[v * 3 + 1] - HIP) / (WAIST - HIP)) * carried[v] : 0;
            double arm = 0;
            for (int b = 0; b < nb; b++) if (lower[b]) arm += profile[v * nb + b];
            much *= (float) Math.max(0, Math.min(1, 1.5 - 1.5 * arm));
            if (much <= 0) continue;
            int found = body.cloudGrid.nearest(g[v * 3], g[v * 3 + 1], g[v * 3 + 2], K, REACH, idx, dist);
            if (found == 0 || !skinUnder(body, head, profile, v, idx, dist, found, c)) continue;
            double x = g[v * 3] - c[0], y = g[v * 3 + 1] - c[1], z = g[v * 3 + 2] - c[2], gap = Math.sqrt(x * x + y * y + z * z);
            if (gap <= keep / 4) continue;
            double to = gap > keep ? keep + (gap - keep) * share : gap;
            to += (room - forward * z / gap) * Math.max(0, Math.min(1, 2 * gap / keep - 0.5));
            double by = much * (Math.max(to, keep / 4) / gap - 1);
            pull[v * 3] = (float) (x * by);
            pull[v * 3 + 1] = (float) (y * by);
            pull[v * 3 + 2] = (float) (z * by);
        }
        for (int i = 0; i < g.length; i++) g[i] += pull[i];
        neighbours.keepShape(p, g);
        return true;
    }

    /** The skin under a point: near it, on the bones it moves with, and not on the head. */
    private static boolean skinUnder(Garments.Body body, int head, float[] profile, int v, int[] idx, float[] dist, int found, double[] c) {
        int nb = body.bones.length;
        double length = 0, sum = 0;
        for (int b = 0; b < nb; b++) length += profile[v * nb + b] * profile[v * nb + b];
        length = Math.sqrt(length) + 1e-9;
        Arrays.fill(c, 0);
        for (int j = 0; j < found; j++) {
            int s = idx[j];
            double dot = 0, own = 0, r = dist[j] - 0.9 * dist[0] + BLUNT, onHead = 0;
            for (int k = 0; k < 4; k++) {
                float w = body.cloudWeights[s * 4 + k];
                if ((body.cloudBones[s * 4 + k] & 0xff) == head) onHead += w;
                dot += w * profile[v * nb + (body.cloudBones[s * 4 + k] & 0xff)];
                own += w * w;
            }
            if (onHead > 0.5) continue;
            double w = (Math.min(1, dot / (length * (Math.sqrt(own) + 1e-9))) + LEAST_ALIKE) / (r * r);
            for (int k = 0; k < 3; k++) c[k] += w * body.cloud[s * 6 + k];
            sum += w;
        }
        if (sum <= 0) return false;
        for (int k = 0; k < 3; k++) c[k] /= sum;
        return true;
    }

    private static float smooth(float t) {
        t = Math.max(0, Math.min(1, t));
        return t * t * (3 - 2 * t);
    }
}
