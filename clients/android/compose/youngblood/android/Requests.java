package youngblood.android;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Lets the Blood code wait for the server on other threads than the main one. */
final class Requests {
    private static final ExecutorService threads = Executors.newFixedThreadPool(3); // enough for a page and what it refers to

    /** Waits for the server, and returns the answer for {@link App#answer}. */
    private static native long carryOut(long job);
    /** Drops an answer that nobody waits for any more. */
    static native void forget(long answer);

    /** bridge.c calls this for each request. `app` is the handle of the app that asks. */
    @SuppressWarnings("unused")
    private static void send(long app, long job) {
        App asker = App.of(app);
        threads.execute(() -> asker.answer(carryOut(job), null));
    }

    private Requests() {}
}
