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

/** Gives every wall, window frame and door frame that a player builds its own 3D model. */
public final class Walls implements Addon {
    private static final int LOOKS_PER_FRAME = 6;
    private static final String[] SETTINGS = {"wood", "logs", "stone", "brick", "metal", "paint"};

    private final Map<IsoThumpable, ModelRef> shown = new IdentityHashMap<>();
    private final ArrayDeque<IsoThumpable> round = new ArrayDeque<>();
    private AddonModels host;
    private AddonSettings settings;
    private Models models;

    @Override
    public void enable(AddonContext context) {
        host = context.models();
        settings = context.settings();
        models = new Models(host);
        host.provide((object, sprite) -> object instanceof IsoThumpable thing ? show(thing) : ModelRef.NONE, sprites());
        context.view().listen(state -> lookAgain());
        for (String setting : SETTINGS) {
            context.settings().onChange(setting, () -> shown.keySet().forEach(host::changed));
        }

        context.shaders().snippets().add(SnippetPoint.SURFACE, "rvfPaint", Paint.GLSL);
    }

    private String[] sprites() {
        Set<String> names = new TreeSet<>(Material.sprites());
        names.addAll(Finishes.sprites());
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

        Wall wall = site.built(thing);
        if (wall == null || !wanted(wall.material().family())) {
            return ModelRef.NONE;
        }

        boolean north = thing.getNorth();
        int finish = settings.toggle("paint") ? wall.finish() : 0;
        return models.get(Plan.piece(site, square.getX(), square.getY(), north, wall), north, finish);
    }

    private boolean wanted(Family family) {
        return settings.toggle(family.setting);
    }

    /** A new neighbour, a roof or a closed room changes walls that were drawn before, so each is asked again now and then. */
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
