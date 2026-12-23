package rvf.walls;

import java.util.ArrayDeque;
import java.util.IdentityHashMap;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import rvf.walls.Material.Family;
import rvf.walls.Plan.Wall;
import viewpoint.api.Addon;
import viewpoint.api.AddonContext;
import viewpoint.api.AddonModels;
import viewpoint.api.AddonSettings;
import viewpoint.api.models.ModelRef;
import viewpoint.api.render.SnippetPoint;
import zombie.iso.IsoGridSquare;
import zombie.iso.objects.IsoThumpable;
import zombie.scripting.entity.GameEntityScript;

/** Gives every wall, window frame, door frame and door that a player builds its own 3D model. */
public final class Walls implements Addon {
    private static final int LOOKS_PER_FRAME = 6;
    private static final String[] SETTINGS = {"wood", "logs", "stone", "brick", "metal", "doors", "paint", "damage"};

    private final Map<IsoThumpable, ModelRef> shown = new IdentityHashMap<>();
    private final ArrayDeque<IsoThumpable> round = new ArrayDeque<>();
    private final GameDoors gameDoors = new GameDoors();
    private AddonModels host;
    private AddonSettings settings;
    private Models models;

    @Override
    public void enable(AddonContext context) {
        host = context.models();
        settings = context.settings();
        models = new Models(host);
        host.provide((object, sprite) -> object instanceof IsoThumpable thing ? show(thing) : ModelRef.NONE, sprites());
        context.view().listen(state -> eachFrame());
        for (String setting : SETTINGS) {
            context.settings().onChange(setting, this::redraw);
        }

        context.shaders().snippets().add(SnippetPoint.SURFACE, "rvfPaint", Paint.GLSL);
    }

    @Override
    public void disable() {
        gameDoors.bringBack();
    }

    private String[] sprites() {
        Set<String> names = new TreeSet<>(Material.sprites());
        names.addAll(Finishes.sprites());
        names.addAll(Door.sprites());
        return names.toArray(String[]::new);
    }

    private ModelRef show(IsoThumpable thing) {
        ModelRef model = choose(thing);
        if (shown.put(thing, model) == null) {
            round.add(thing);
        }

        return model;
    }

    private ModelRef choose(IsoThumpable thing) {
        IsoGridSquare square = thing.getSquare();
        if (square == null) {
            return ModelRef.NONE;
        }

        Site site = new Site(square.getZ());
        if (thing.isCorner()) {
            return site.cornerTaken(square) ? models.speck : ModelRef.NONE;
        }

        if (thing.isDoor()) {
            return door(thing, site);
        }

        Wall wall = site.built(thing);
        if (wall == null || !wanted(wall.material().family())) {
            return ModelRef.NONE;
        }

        boolean north = thing.getNorth();
        int finish = settings.toggle("paint") ? wall.finish() : 0;
        return models.get(Plan.piece(site, square.getX(), square.getY(), north, wall).worn(harm(thing)), north, finish);
    }

    private ModelRef door(IsoThumpable thing, Site site) {
        GameEntityScript recipe = thing.getEntityScript();
        Door door = Door.of(recipe == null ? null : recipe.getName(), thing.getSpriteName());
        if (door == null || !settings.toggle("doors")) {
            return ModelRef.NONE;
        }

        return models.get(door.piece(thing.IsOpen(), thing.getNorth(), site.flipped(thing)).worn(harm(thing)), thing.getNorth(), 0);
    }

    private Harm harm(IsoThumpable thing) {
        return settings.toggle("damage") ? Harm.of(thing.getHealth(), thing.getMaxHealth()) : Harm.WHOLE;
    }

    private boolean wanted(Family family) {
        return settings.toggle(family.setting);
    }

    private void redraw() {
        chooseDoors();
        shown.keySet().forEach(host::changed);
    }

    private void eachFrame() {
        chooseDoors();
        lookAgain();
    }

    private void chooseDoors() {
        if (settings.toggle("doors")) {
            gameDoors.putAway(host::changed);
        } else {
            gameDoors.bringBack();
        }
    }

    /** A new neighbour, a roof, a closed room or a blow changes walls that were drawn before, so each is asked again now and then. */
    private void lookAgain() {
        for (int i = Math.min(LOOKS_PER_FRAME, round.size()); i > 0; i--) {
            IsoThumpable thing = round.poll();
            IsoGridSquare square = thing.getSquare();
            if (square == null || !square.getObjects().contains(thing)) {
                shown.remove(thing);
                continue;
            }

            round.add(thing);
            if (choose(thing) != shown.get(thing)) {
                host.changed(thing);
            }
        }
    }
}
