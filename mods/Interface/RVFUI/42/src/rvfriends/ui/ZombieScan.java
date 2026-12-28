package rvfriends.ui;

import java.util.ArrayList;

import se.krka.kahlua.integration.annotations.LuaMethod;
import se.krka.kahlua.vm.KahluaTable;
import zombie.characters.IsoZombie;

public final class ZombieScan {
    public ZombieScan() {
    }

    @LuaMethod(name = "RVFUI_zombiesAround", global = true)
    public static ArrayList<IsoZombie> around(ArrayList<IsoZombie> zombies, double x, double y, double z, double range) {
        ArrayList<IsoZombie> found = new ArrayList<>();
        for (IsoZombie zombie : zombies) {
            if (zombie == null) continue;
            double dx = zombie.getX() - x, dy = zombie.getY() - y;
            if (dx * dx + dy * dy <= range * range && Math.abs(zombie.getZ() - z) < 1 && !zombie.isDead()) found.add(zombie);
        }
        return found;
    }

    @LuaMethod(name = "RVFUI_zombiesSensed", global = true)
    public static ArrayList<IsoZombie> sensed(ArrayList<IsoZombie> zombies, KahluaTable frame, double range) {
        double x = MapMarks.number(frame, "x"), y = MapMarks.number(frame, "y");
        double fx = MapMarks.number(frame, "fx"), fy = MapMarks.number(frame, "fy");
        double arc = MapMarks.number(frame, "arc"), hear = MapMarks.number(frame, "hear");
        int player = (int) MapMarks.number(frame, "pn");
        boolean onlyInSight = Boolean.TRUE.equals(frame.rawget("fair"));
        ArrayList<IsoZombie> found = around(zombies, x, y, MapMarks.number(frame, "z"), range);
        found.removeIf(zombie -> {
            if (zombie.getTargetAlpha(player) <= 0) return true;
            if (!onlyInSight) return false;
            double dx = zombie.getX() - x, dy = zombie.getY() - y, distance = Math.sqrt(dx * dx + dy * dy);
            return distance >= hear && dx * fx + dy * fy < distance * arc;
        });
        return found;
    }
}
