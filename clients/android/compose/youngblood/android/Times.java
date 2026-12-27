package youngblood.android;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Instant;
import java.time.ZoneId;
import java.time.zone.ZoneOffsetTransition;
import java.time.zone.ZoneRules;
import java.util.Arrays;

/** Tells the app about the phone's time zone. */
final class Times {
    /** Enough until after 2200, where the clocks change twice a year. */
    private static final int MAX_CHANGES = 512;

    /**
     * bridge.c calls this. Returns when the clocks change in the phone's time zone, as pairs of the moment in Unix seconds
     * and how far local time is ahead of UTC from then on.
     */
    @SuppressWarnings("unused")
    private static byte[] zone() {
        ZoneRules rules = ZoneId.systemDefault().getRules();
        ByteBuffer made = ByteBuffer.allocate(16 * MAX_CHANGES).order(ByteOrder.LITTLE_ENDIAN);
        Instant from = Instant.EPOCH;
        made.putLong(from.getEpochSecond()).putLong(rules.getOffset(from).getTotalSeconds());
        while (made.hasRemaining()) {
            ZoneOffsetTransition next = rules.nextTransition(from);
            if (next == null) break;
            from = next.getInstant();
            made.putLong(from.getEpochSecond()).putLong(next.getOffsetAfter().getTotalSeconds());
        }
        return Arrays.copyOf(made.array(), made.position());
    }

    private Times() {}
}
