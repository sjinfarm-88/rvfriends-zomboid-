package rvfriends.compat;

import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.Field;
import java.security.ProtectionDomain;
import java.util.ArrayList;
import java.util.List;

import net.bytebuddy.jar.asm.ClassReader;
import net.bytebuddy.jar.asm.ClassVisitor;
import net.bytebuddy.jar.asm.ClassWriter;
import net.bytebuddy.jar.asm.MethodVisitor;
import net.bytebuddy.jar.asm.Opcodes;
import net.bytebuddy.jar.asm.commons.ClassRemapper;
import net.bytebuddy.jar.asm.commons.SimpleRemapper;

/** Points True Ballistics and Project Viewpoint ADS calls at game methods whose shape changed in 42.23. */
public final class CallSiteFixes implements ClassFileTransformer {
    static final String TAG = "[RVFriendsCompat] ";

    private static final String HIT_DATA = "zombie/CombatManager$HitData";
    private static final String HIT_DATA_OLD = "(BZZZZ)V", HIT_DATA_NEW = "(BZZZZZ)V";
    private static final String COMBAT = "zombie/CombatManager";
    private static final String CALC_OLD =
        "(Lzombie/characters/IsoLivingCharacter;Lzombie/inventory/types/HandWeapon;Lzombie/iso/IsoMovingObject;Z)L" + HIT_DATA + ";";
    private static final String CALC_NEW =
        "(Lzombie/characters/IsoLivingCharacter;Lzombie/inventory/types/HandWeapon;Lzombie/iso/IsoMovingObject;ZZ)L" + HIT_DATA + ";";
    private static final String OLD_ANTICHEAT_TYPE = "zombie/network/anticheats/AntiCheatHitLongDistance$IAntiCheat";
    private static final String NEW_ANTICHEAT_TYPE = "zombie/network/anticheats/IAntiCheat";
    private static final String CLIENT = "zombie/network/GameClient";
    private static final String LONG_DISTANCE = "zombie/network/anticheats/AntiCheatHitLongDistance";
    private static final String VALIDATE_DESC =
        "(Lzombie/core/raknet/UdpConnection;Lzombie/network/packets/INetworkPacket;)Lzombie/network/anticheats/Result;";
    private static final String SHIMS = "rvfriends/compat/Shims";

    private static final List<String> changed = new ArrayList<>();

    static String install() {
        try {
            Instrumentation inst = instrumentation();
            CallSiteFixes fixes = new CallSiteFixes();
            inst.addTransformer(fixes, true);
            List<Class<?>> loaded = new ArrayList<>();
            for (Class<?> c : inst.getAllLoadedClasses()) {
                if (inScope(c.getName().replace('.', '/')) && inst.isModifiableClass(c)) loaded.add(c);
            }
            if (!loaded.isEmpty()) inst.retransformClasses(loaded.toArray(new Class<?>[0]));
            return "42.23 call fixes for True Ballistics and Project Viewpoint ADS are on (already loaded and checked: "
                + loaded.size() + ").";
        } catch (Throwable t) {
            return "42.23 call fixes could not start, True Ballistics and ADS run unchanged: " + t;
        }
    }

    private static Instrumentation instrumentation() throws ReflectiveOperationException {
        Field f = Class.forName("me.zed_0xff.zombie_buddy.Loader").getDeclaredField("g_instrumentation");
        f.setAccessible(true);
        return (Instrumentation) f.get(null);
    }

    static boolean inScope(String internalName) {
        return internalName.startsWith("vtb/") || internalName.startsWith("pvads/") || internalName.equals(LONG_DISTANCE);
    }

    @Override
    public byte[] transform(ClassLoader loader, String className, Class<?> redefined, ProtectionDomain domain, byte[] bytes) {
        if (className == null || !inScope(className)) return null;
        try {
            return rewrite(className, bytes);
        } catch (Throwable t) {
            System.out.println(TAG + "left " + className + " unchanged: " + t);
            return null;
        }
    }

    static byte[] rewrite(String className, byte[] bytes) {
        ClassReader reader = new ClassReader(bytes);
        ClassWriter writer = new ClassWriter(ClassWriter.COMPUTE_MAXS);
        boolean[] touched = {false};
        ClassVisitor calls = new ClassVisitor(Opcodes.ASM9, writer) {
            @Override
            public MethodVisitor visitMethod(int access, String name, String desc, String signature, String[] exceptions) {
                MethodVisitor mv = super.visitMethod(access, name, desc, signature, exceptions);
                boolean longDistanceCheck = className.equals(LONG_DISTANCE) && name.equals("validate") && desc.equals(VALIDATE_DESC);
                return new CallSites(mv, touched, longDistanceCheck);
            }
        };
        SimpleRemapper types = new SimpleRemapper(Opcodes.ASM9, OLD_ANTICHEAT_TYPE, NEW_ANTICHEAT_TYPE) {
            @Override
            public String map(String key) {
                String to = super.map(key);
                if (to != null) touched[0] = true;
                return to;
            }
        };
        reader.accept(new ClassRemapper(calls, types), 0);
        if (!touched[0]) return null;
        synchronized (changed) {
            if (!changed.contains(className)) {
                changed.add(className);
                System.out.println(TAG + "pointed " + className.replace('/', '.') + " at the 42.23 game methods");
            }
        }
        return writer.toByteArray();
    }

    private static final class CallSites extends MethodVisitor {
        private final boolean[] touched;
        private final boolean longDistanceCheck;
        private int lastLoadedSlot = -1;
        private int rolledHitDataSlot = -1;

        CallSites(MethodVisitor mv, boolean[] touched, boolean longDistanceCheck) {
            super(Opcodes.ASM9, mv);
            this.touched = touched;
            this.longDistanceCheck = longDistanceCheck;
        }

        @Override
        public void visitVarInsn(int opcode, int slot) {
            lastLoadedSlot = opcode == Opcodes.ALOAD ? slot : -1;
            super.visitVarInsn(opcode, slot);
        }

        @Override
        public void visitInsn(int opcode) {
            lastLoadedSlot = -1;
            if (longDistanceCheck && opcode == Opcodes.ARETURN) {
                super.visitVarInsn(Opcodes.ALOAD, 2);
                super.visitMethodInsn(Opcodes.INVOKESTATIC, SHIMS, "widenLongDistance",
                    "(Lzombie/network/anticheats/Result;Ljava/lang/Object;)Lzombie/network/anticheats/Result;", false);
                touched[0] = true;
            }
            super.visitInsn(opcode);
        }

        @Override
        public void visitMethodInsn(int opcode, String owner, String name, String desc, boolean isInterface) {
            int loaded = lastLoadedSlot;
            lastLoadedSlot = -1;
            if (owner.equals(HIT_DATA) && name.equals("isPiercedTargetDamageReduction") && loaded >= 0) {
                rolledHitDataSlot = loaded;
            } else if (opcode == Opcodes.INVOKESPECIAL && owner.equals(HIT_DATA) && name.equals("<init>") && desc.equals(HIT_DATA_OLD)) {
                if (rolledHitDataSlot >= 0) {
                    super.visitVarInsn(Opcodes.ALOAD, rolledHitDataSlot);
                    super.visitMethodInsn(Opcodes.INVOKEVIRTUAL, HIT_DATA, "isMiss", "()Z", false);
                    rolledHitDataSlot = -1;
                } else {
                    super.visitInsn(Opcodes.ICONST_0);
                }
                touched[0] = true;
                super.visitMethodInsn(opcode, owner, name, HIT_DATA_NEW, isInterface);
                return;
            } else if (owner.equals(COMBAT) && name.equals("calculateHitData") && desc.equals(CALC_OLD)) {
                super.visitInsn(Opcodes.ICONST_0);
                touched[0] = true;
                super.visitMethodInsn(opcode, owner, name, CALC_NEW, isInterface);
                return;
            } else if (owner.equals(CLIENT) && name.equals("getPlayers") && desc.equals("()Ljava/util/ArrayList;")) {
                super.visitMethodInsn(opcode, owner, name, "()Ljava/util/List;", isInterface);
                super.visitMethodInsn(Opcodes.INVOKESTATIC, SHIMS, "asArrayList", "(Ljava/util/List;)Ljava/util/ArrayList;", false);
                touched[0] = true;
                return;
            }
            super.visitMethodInsn(opcode, owner, name, desc, isInterface);
        }
    }
}
