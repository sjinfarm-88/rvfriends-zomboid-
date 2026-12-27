package rvfriends.roadphysics;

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
        float bigHitsCountMore = size * size;
        atLeft = (atLeft * weight + other.atLeft * bigHitsCountMore) / (weight + bigHitsCountMore);
        atFront = (atFront * weight + other.atFront * bigHitsCountMore) / (weight + bigHitsCountMore);
        weight += bigHitsCountMore;
        strongest = Math.max(strongest, size);
    }

    float size() {
        return (float) Math.sqrt(dvLeft * dvLeft + dvFront * dvFront + dvUp * dvUp);
    }
}
