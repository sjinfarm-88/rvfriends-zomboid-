package rvfriends.drivingview;

final class Ride {
    static final float STOREY = 2.4494896f;

    final long frame;
    final boolean starts;
    final float[] toStepBefore, toTwoBefore;

    Ride(long frame, boolean starts, float[] toStepBefore, float[] toTwoBefore) {
        this.frame = frame;
        this.starts = starts;
        this.toStepBefore = toStepBefore;
        this.toTwoBefore = toTwoBefore;
    }

    static Ride between(Place now, Place last, Place earlier) {
        Place stepBefore = last != null && last.frame == now.frame - 1 ? last : now;
        Place twoBefore = stepBefore != now && earlier != null && earlier.frame == now.frame - 2 ? earlier : stepBefore;
        return new Ride(now.frame, stepBefore == now, now.to(stepBefore), now.to(twoBefore));
    }

    /** Forced by the game and Viewpoint: places count squares east and south and storeys up, scenes run west, up and north. */
    static final class Place {
        final long frame;
        final double x, y, z;
        final float yaw, pitch;
        final float[] direction;

        Place(long frame, double x, double y, double z, float yaw, float pitch, float[] direction) {
            this.frame = frame;
            this.x = x;
            this.y = y;
            this.z = z;
            this.yaw = yaw;
            this.pitch = pitch;
            this.direction = direction.clone();
        }

        float[] to(Place other) {
            return new float[] {
                (float) -(other.x - x), (float) (other.z - z) * STOREY, (float) -(other.y - y),
                other.direction[0] - direction[0], other.direction[1] - direction[1], other.direction[2] - direction[2]};
        }
    }
}
