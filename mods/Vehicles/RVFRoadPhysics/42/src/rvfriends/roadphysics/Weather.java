package rvfriends.roadphysics;

import java.util.HashMap;
import java.util.Map;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.IsoPuddles;
import zombie.iso.IsoWorld;
import zombie.iso.weather.ClimateManager;

/** What lies under a wheel: the kind of ground from the floor's picture, and the water, snow and ice on it. */
final class Weather {
    private static final Map<String, Ground> SEEN = new HashMap<>();
    private static final float FREEZES = -1f;

    /** 0 to 1, in the open. */
    static float rain;
    static float ice;

    static void look() {
        ClimateManager climate = ClimateManager.getInstance();
        float falling = climate.isRaining() ? climate.getPrecipitationIntensity() : 0f;
        float lying = IsoPuddles.getInstance().getWetGroundFinalValue();
        rain = Math.min(1f, Math.max(falling * 5f, lying * 3f));
        float cold = FREEZES - climate.getTemperature();
        ice = cold > 0f ? Math.min(1f, cold / 5f) * Math.min(0.8f, lying * 2f) : 0f;
    }

    static IsoGridSquare square(float x, float y, float z) {
        return IsoWorld.instance.currentCell.getGridSquare((int) Math.floor(x), (int) Math.floor(y), (int) Math.floor(z));
    }

    static Ground ground(IsoGridSquare square) {
        IsoObject floor = square == null ? null : square.getFloor();
        String name = floor == null || floor.getSprite() == null ? null : floor.getSprite().getName();
        return name == null ? Ground.ASPHALT : SEEN.computeIfAbsent(name, Weather::named);
    }

    static boolean snow(IsoGridSquare square) {
        return square != null && IsoWorld.instance.currentCell.gridSquareIsSnow(square.getX(), square.getY(), square.getZ());
    }

    static Ground named(String sprite) {
        int cut = sprite.lastIndexOf('_');
        String sheet = cut < 0 ? sprite : sprite.substring(0, cut);
        String tile = sprite.substring(cut + 1);
        int number = tile.isEmpty() || !tile.chars().allMatch(Character::isDigit) ? -1 : Integer.parseInt(tile);
        if (sheet.startsWith("blends_natural_01")) {
            if (number == 0 || number >= 5 && number <= 7) return Ground.SAND;
            if (number == 64 || number >= 69 && number <= 71) return Ground.DIRT;
            return Ground.GRASS;
        }
        if (sheet.startsWith("blends_street_01") && (number == 48 || number >= 53 && number <= 55)) return Ground.GRAVEL;
        if (sheet.startsWith("industry_railroad")) return Ground.GRAVEL;
        if (sheet.startsWith("floors_exterior_natural")) return Ground.DIRT;
        return Ground.ASPHALT;
    }

    private Weather() {}
}
