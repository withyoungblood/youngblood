package youngblood.android;

import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.SocketTimeoutException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import org.bloodlang.ui.BloodView;

/** Listens to the server for changes that were made elsewhere, while someone is signed in and the app is on the screen. */
final class Live {
    /** What {@link #listen} returns when the connection ended and it should be called again. */
    private static final long AGAIN = 2;
    private static final long PAUSE_MS = 5_000;

    // Guarded by the class. The view has a thread of its own, and Android tells the activity about the screen on another.
    private static BloodView view;
    private static boolean isOnScreen;
    private static long app;
    private static byte[] token = {};
    private static Listener listener;

    /** Listens until the connection ends, and calls {@link #deliver} for each piece of news. */
    private static native long listen(byte[] token);

    static synchronized void answerTo(BloodView asker) {
        view = asker;
        token = new byte[0]; // the new view's app says who is signed in
        restart();
    }

    static synchronized void stopAnswering(BloodView asker) {
        if (view != asker) return;
        view = null;
        restart();
    }

    static synchronized void setOnScreen(boolean value) {
        isOnScreen = value;
        restart();
    }

    /** bridge.c calls this when someone signs in or out. `session` is empty when nobody is signed in. */
    @SuppressWarnings("unused")
    private static synchronized void follow(long asker, byte[] session) {
        app = asker;
        token = session;
        restart();
    }

    /** bridge.c calls this from inside {@link #listen}. Returns whether anyone still wants the news. */
    @SuppressWarnings("unused")
    private static boolean deliver(long news) {
        Listener here = (Listener) Thread.currentThread();
        return !here.isStopped && here.view.postEvent(Requests.ANSWERED, Requests.message(here.app, news));
    }

    private static void restart() {
        if (listener != null) listener.end();
        listener = null;
        if (view == null || !isOnScreen || token.length == 0) return;
        listener = new Listener(view, app, token);
        listener.start();
    }

    /** One session's connection, which is opened again each time it is lost. Web uses it for the request made on this thread. */
    static final class Listener extends Thread {
        /** The server sends something at least every 20 seconds. */
        private static final int SILENCE_MS = 50_000;

        private final BloodView view;
        private final long app;
        private final byte[] token;
        private volatile boolean isStopped;
        private volatile HttpURLConnection connection;

        private Listener(BloodView view, long app, byte[] token) {
            super("Live updates");
            this.view = view;
            this.app = app;
            this.token = token;
        }

        @Override public void run() {
            try {
                while (!isStopped && listen(token) == AGAIN) Thread.sleep(PAUSE_MS);
            } catch (InterruptedException e) {
                // It was told to end.
            }
        }

        /** Web calls this before it connects. */
        void use(HttpURLConnection next) {
            next.setReadTimeout(SILENCE_MS);
            next.setRequestProperty("Accept-Encoding", "identity"); // or Android could hold back events to unpack them
            connection = next;
        }

        /** Web calls this before each read, because `end` can't close a connection that isn't open yet. */
        void check() throws IOException {
            if (isStopped) throw new SocketTimeoutException();
        }

        private void end() {
            isStopped = true;
            interrupt();
            HttpURLConnection open = connection;
            // Closing takes the network, which Android forbids on the thread that calls this.
            if (open != null) new Thread(open::disconnect, "Live updates end").start();
        }
    }

    private Live() {}
}
