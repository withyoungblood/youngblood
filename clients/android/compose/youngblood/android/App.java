package youngblood.android;

import android.os.Handler;
import android.os.Looper;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** One run of the app, from when it opens until it closes. Everything here runs on the main thread, unless it says otherwise. */
public final class App {
    // The kinds of event, as in compose_shell.blood.
    private static final int USED = 1, ANSWERED = 2, ZONE = 3, BACK = 4;
    /** Android can start an app again before the last one has closed. */
    private static final Map<Long, App> running = new HashMap<>();
    private static final Handler main = new Handler(Looper.getMainLooper());

    /** What shows the screens. */
    public interface Display { void show(String json, boolean canGoBack); }

    private final Display display;
    private final long handle = Blood.open();
    private final Live live = new Live(this);
    private boolean isClosed;

    /** Shows the first screen at once. Call {@link #setOnScreen} next, because the app sends no request before that. */
    public App(Display display) {
        this.display = display;
        running.put(handle, this);
        show();
    }

    /** The app that bridge.c names. It is in the middle of an event then, so it is still running. */
    static App of(long handle) { return running.get(handle); }

    /** What the person did, with the key of the part they used and what that holds now. */
    public void use(String key, String value) { tell(USED, (key + "\n" + value).getBytes(StandardCharsets.UTF_8)); }

    public void back() { tell(BACK, new byte[0]); }

    /** The phone may have moved to another time zone. */
    public void checkZone() { tell(ZONE, new byte[0]); }

    public void setOnScreen(boolean value) {
        live.setOnScreen(value);
        if (value) checkZone(); // nobody told the app while it was away
    }

    public void close() {
        if (isClosed) return;
        isClosed = true;
        live.setOnScreen(false);
        running.remove(handle);
        Blood.close(handle);
    }

    Live live() { return live; }

    /** Any thread can call this with an answer from Blood. It is dropped if the app has closed, or `listener` has stopped. */
    void answer(long answer, Live.Listener listener) {
        main.post(() -> {
            if (isClosed || listener != null && listener.isStopped()) Requests.forget(answer);
            else tell(ANSWERED, ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN).putLong(answer).array());
        });
    }

    private void tell(int kind, byte[] data) {
        if (isClosed) return;
        Blood.event(handle, kind, data);
        show();
    }

    private void show() {
        byte[] screens = Blood.screens(handle);
        display.show(new String(screens, 1, screens.length - 1, StandardCharsets.UTF_8), screens[0] == 1);
    }
}
