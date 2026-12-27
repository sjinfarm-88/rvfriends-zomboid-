package rvfriends.seatbelts;

import se.krka.kahlua.vm.KahluaTable;
import zombie.Lua.LuaManager;
import zombie.characters.IsoGameCharacter;

public class CrashInjury {
    /** What is left of a crash for this person, by RVFSeatBelts.crashDamage in RVFSeatBelts_Server.lua; the full amount if that fails. */
    public static float afterBelt(IsoGameCharacter person, float damage) {
        if (!(LuaManager.env.rawget("RVFSeatBelts") instanceof KahluaTable belts)) {
            return damage;
        }
        Object rule = belts.rawget("crashDamage");
        if (rule == null) {
            return damage;
        }
        Object[] result = LuaManager.caller.pcall(LuaManager.thread, rule, person, Double.valueOf(damage));
        if (result.length > 1 && Boolean.TRUE.equals(result[0]) && result[1] instanceof Double left) {
            return Math.max(0.0F, Math.min(damage, left.floatValue()));
        }
        return damage;
    }
}
