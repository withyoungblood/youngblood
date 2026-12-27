package youngblood.android;

import android.util.Log;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.ProtocolException;
import java.net.SocketTimeoutException;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

/** Sends the app's requests the way Android does, with the certificates it trusts. The shared package says what each method does. */
final class Web {
    /** How long an answer may still be arriving after its request began. */
    private static final long LIMIT_NS = 30_000_000_000L;
    private static final Map<Integer, InputStream> answers = new HashMap<>(); // guarded by itself
    private static int last;
    /** The address of the app's server, from its manifest. The activity sets it before it starts the Blood code. */
    static volatile String server = "";

    /** For `server` in shell.blood. */
    @SuppressWarnings("unused")
    private static byte[] server() { return server.getBytes(StandardCharsets.UTF_8); }

    /** bridge.c calls this and the methods below. The headers are `Name: value` lines. */
    @SuppressWarnings("unused")
    private static long open(byte[] method, byte[] url, byte[] headers, byte[] body, long timeoutMs) {
        HttpURLConnection connection = null;
        Live.Listener listener = Thread.currentThread() instanceof Live.Listener live ? live : null;
        boolean isOpen = false;
        try {
            long end = System.nanoTime() + LIMIT_NS;
            connection = (HttpURLConnection) new URL(text(url)).openConnection();
            connection.setRequestMethod(text(method));
            // A redirect could send the sign-in token to another server, so it counts as the answer.
            connection.setInstanceFollowRedirects(false);
            // Answers hold private data, so none of them are written to the disk.
            connection.setUseCaches(false);
            int timeout = (int) Math.max(1, Math.min(timeoutMs, LIMIT_NS / 1_000_000));
            connection.setConnectTimeout(timeout);
            connection.setReadTimeout(timeout);
            for (String line : text(headers).split("\n")) {
                int colon = line.indexOf(": ");
                if (colon > 0) connection.setRequestProperty(line.substring(0, colon), line.substring(colon + 2));
            }
            if (listener != null) listener.use(connection);
            if (body.length > 0) {
                connection.setDoOutput(true);
                connection.setFixedLengthStreamingMode(body.length); // so Android can't send it a second time by itself
                try (OutputStream out = connection.getOutputStream()) { out.write(body); }
            }
            int status = connection.getResponseCode();
            if (status < 100 || status > 999) throw new ProtocolException();
            // Only what a listener reads has no end. Any other answer has to be whole, because `read` can't report a failure.
            isOpen = listener != null && status == 200;
            InputStream answer = isOpen ? connection.getInputStream() : new ByteArrayInputStream(readAll(connection, status, end));
            synchronized (answers) {
                answers.put(++last, answer);
                return ((long) last << 16) | status;
            }
        } catch (IOException | RuntimeException e) {
            // Without the message, which could hold the address.
            Log.w("Youngblood", "No answer from the server: " + e.getClass().getSimpleName());
            return 0;
        } finally {
            if (connection != null && !isOpen) connection.disconnect();
        }
    }

    private static byte[] readAll(HttpURLConnection connection, int status, long end) throws IOException {
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        try (InputStream in = status >= 400 ? connection.getErrorStream() : connection.getInputStream()) {
            if (in == null) return new byte[0];
            byte[] part = new byte[65_536];
            for (int count; (count = in.read(part)) != -1; ) {
                all.write(part, 0, count);
                if (System.nanoTime() > end) throw new SocketTimeoutException();
            }
        }
        return all.toByteArray();
    }

    /** Waits for the next part of an answer. Returns at most `limit` bytes, or none at the end. */
    @SuppressWarnings("unused")
    private static byte[] read(int id, int limit) {
        InputStream answer;
        synchronized (answers) { answer = answers.get(id); }
        if (answer == null) return new byte[0];
        try {
            if (Thread.currentThread() instanceof Live.Listener listener) listener.check();
            byte[] part = new byte[limit];
            return Arrays.copyOf(part, Math.max(0, answer.read(part)));
        } catch (IOException | RuntimeException e) {
            return new byte[0]; // a listener's connection was lost, or closed by `Live`
        }
    }

    @SuppressWarnings("unused")
    private static void close(int id) {
        InputStream answer;
        synchronized (answers) { answer = answers.remove(id); }
        if (answer == null) return;
        try {
            answer.close();
        } catch (IOException | RuntimeException e) {
            // There is nothing left to do with it.
        }
    }

    private static String text(byte[] bytes) { return new String(bytes, StandardCharsets.UTF_8); }

    private Web() {}
}
