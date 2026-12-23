package rvfriends.roadphysics;

/** One push from outside, or several that belong together: the change of speed in the car's own directions, in m/s, and where it landed, in m from the middle. */
final class Blow {
    float dvLeft;
    float dvFront;
    float dvUp;
    float atLeft;
    float atFront;
    float before;
    float strongest;
    private float weight;

    void clear() {
        dvLeft = dvFront = dvUp = atLeft = atFront = before = strongest = weight = 0f;
    }

    boolean none() {
        return weight == 0f;
    }

    void add(Blow other) {
        float size = other.size();
        if (size == 0f) return;
        if (none()) before = other.before;
        dvLeft += other.dvLeft;
        dvFront += other.dvFront;
        dvUp += other.dvUp;
        // squared, so that the small knocks of a rebound don't move the place where the car was really hit
        float counts = size * size;
        atLeft = (atLeft * weight + other.atLeft * counts) / (weight + counts);
        atFront = (atFront * weight + other.atFront * counts) / (weight + counts);
        weight += counts;
        strongest = Math.max(strongest, size);
    }

    float size() {
        return (float) Math.sqrt(dvLeft * dvLeft + dvFront * dvFront + dvUp * dvUp);
    }
}
