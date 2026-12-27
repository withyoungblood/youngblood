package youngblood.android;

/** The app's functions that are written in Blood. bridge.c calls them. All run on the main thread. */
final class Blood {
    /** Starts the app, and returns its handle. */
    static native long open();
    static native void close(long app);
    /** The kinds are in {@link App}. */
    static native void event(long app, int kind, byte[] data);
    /** Returns 1 if Back does something in the app or 0 if it leaves it, and then the JSON of the screens. */
    static native byte[] screens(long app);

    private Blood() {}
}
