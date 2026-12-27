package youngblood.android;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.bloodlang.ui.BloodView;

/** Lets the Blood code wait for the server on other threads than the one that draws. */
final class Requests {
    /** The same number as in `ANSWERED` in shell.blood. */
    static final int ANSWERED = 1;
    private static final ExecutorService threads = Executors.newFixedThreadPool(3); // enough for a page and what it refers to
    private static volatile BloodView view;

    /** Waits for the server, and returns the answer for {@link BloodView#postEvent}. */
    private static native long carryOut(long job);
    /** Drops an answer that nobody waits for any more. */
    private static native void forget(long answer);

    static void answerTo(BloodView asker) { view = asker; }

    static void stopAnswering(BloodView asker) { if (view == asker) view = null; }

    /** bridge.c calls this for each request. `app` is the handle of the app that asks. */
    @SuppressWarnings("unused")
    private static void send(long app, long job) {
        BloodView asker = view;
        threads.execute(() -> {
            long answer = carryOut(job);
            // An answer that is on its way to the view as that closes is lost, and its memory with it.
            if (asker == null || !asker.postEvent(ANSWERED, message(app, answer))) forget(answer);
        });
    }

    /** What `answered` in shell.blood reads. */
    static byte[] message(long app, long answer) {
        return ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).putLong(app).putLong(answer).array();
    }

    private Requests() {}
}
