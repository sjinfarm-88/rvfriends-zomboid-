package rvfriends.roadphysics;

import zombie.SoundManager;
import zombie.characters.IsoPlayer;
import zombie.statistics.StatisticCategory;
import zombie.statistics.StatisticType;
import zombie.statistics.StatisticsManager;
import zombie.vehicles.BaseVehicle;

final class Noise {
    /** Forced by the game: its own steps between its three crash sounds, as the speed lost in m/s. */
    private static final float LOUD = 5f / 3f;
    private static final float LOUDEST = 10f;

    static void of(Watch watch) {
        BaseVehicle vehicle = watch.vehicle;
        if (vehicle.getSquare() != null) SoundManager.instance.PlayWorldSound(sound(watch.crash.blow.size()), vehicle.getSquare(), 1f, 20f, 1f, true);
        if (watch.crash.followUp || !(vehicle.getDriverRegardlessOfTow() instanceof IsoPlayer driver) || !driver.isLocalPlayer()) return;
        StatisticsManager.getInstance().incrementStatistic(StatisticType.Player, StatisticCategory.Vehicle, "Vehicle Crash Counter", 1f);
        driver.triggerMusicIntensityEvent("VehicleCrash");
    }

    static void landing(BaseVehicle vehicle) {
        if (vehicle.getSquare() != null) SoundManager.instance.PlayWorldSound(sound(0f), vehicle.getSquare(), 1f, 20f, 1f, true);
    }

    private static String sound(float speedLost) {
        if (speedLost < LOUD) return "VehicleCrash1";
        return speedLost < LOUDEST ? "VehicleCrash2" : "VehicleCrash";
    }

    private Noise() {}
}
