package rvfriends.ui;

import se.krka.kahlua.integration.annotations.LuaMethod;
import se.krka.kahlua.vm.KahluaTable;
import zombie.ui.UIElement;

public final class MapMarks {
    private static final int TICK_STEP = 15;
    private static final int LETTER_STEP = 90;
    private static final int MAJOR_STEP = 45;

    public MapMarks() {
    }

    @LuaMethod(name = "RVFUI_mapDots", global = true)
    public static void dots(UIElement panel, KahluaTable dots, KahluaTable look, double half, KahluaTable color, double alpha) {
        double wx = number(look, "wx"), wy = number(look, "wy");
        double x0 = number(look, "x"), y0 = number(look, "y");
        double ex = number(look, "ex"), ey = number(look, "ey"), sx = number(look, "sx"), sy = number(look, "sy");
        double left = number(look, "left"), top = number(look, "top"), side = number(look, "side");
        boolean round = Boolean.TRUE.equals(look.rawget("round"));
        double r = number(color, "r"), g = number(color, "g"), b = number(color, "b");
        for (int i = 1, n = dots.len(); i <= n; i++) {
            KahluaTable dot = (KahluaTable) dots.rawget(i);
            double dx = number(dot, "x") - wx, dy = number(dot, "y") - wy;
            double x = x0 + dx * ex + dy * sx, y = y0 + dx * ey + dy * sy;
            if (inMap(x - half, y - half, left, top, side, round) && inMap(x + half, y + half, left, top, side, round)) {
                panel.DrawPolygon(null, x - half, y - half, x + half, y - half, x + half, y + half, x - half, y + half, r, g, b, alpha);
            }
        }
    }

    private static boolean inMap(double x, double y, double left, double top, double side, boolean round) {
        if (round) {
            double radius = side / 2, dx = x - left - radius, dy = y - top - radius;
            return dx * dx + dy * dy <= radius * radius;
        }
        return x >= left && y >= top && x <= left + side && y <= top + side;
    }

    @LuaMethod(name = "RVFUI_mapTicks", global = true)
    public static void ticks(UIElement panel, double centre, double radius, double band, double turn, boolean round, KahluaTable color, double alpha) {
        double r = number(color, "r"), g = number(color, "g"), b = number(color, "b");
        for (int bearing = TICK_STEP; bearing < 360; bearing += TICK_STEP) {
            if (bearing % LETTER_STEP == 0) continue;
            boolean major = bearing % MAJOR_STEP == 0;
            double from = radius + band * (major ? 0.17 : 0.31), to = radius + band * (major ? 0.78 : 0.64);
            double angle = turn + Math.toRadians(bearing) - Math.PI / 2, middle = (from + to) / 2, half = (to - from) / 2;
            double nx = Math.cos(angle), ny = Math.sin(angle), x, y;
            if (round) {
                x = centre + nx * middle;
                y = centre + ny * middle;
            } else {
                double widest = Math.max(Math.abs(nx), Math.abs(ny));
                x = centre + nx * middle / widest;
                y = centre + ny * middle / widest;
                boolean upright = Math.abs(ny) >= Math.abs(nx);
                nx = upright ? 0 : nx < 0 ? -1 : 1;
                ny = !upright ? 0 : ny < 0 ? -1 : 1;
            }
            double w = (major ? Math.max(1.5, band * 0.11) : Math.max(1, band * 0.067)) / 2;
            double x1 = x - nx * half, y1 = y - ny * half, x2 = x + nx * half, y2 = y + ny * half;
            panel.DrawPolygon(null, x1 - ny * w, y1 + nx * w, x2 - ny * w, y2 + nx * w, x2 + ny * w, y2 - nx * w, x1 + ny * w, y1 - nx * w,
                r, g, b, alpha * (major ? 0.8 : 0.45));
        }
    }

    static double number(KahluaTable table, String key) {
        return ((Number) table.rawget(key)).doubleValue();
    }
}
