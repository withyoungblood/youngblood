package youngblood.android;

import android.app.Activity;
import android.app.DatePickerDialog;
import android.app.Dialog;
import android.app.TimePickerDialog;
import android.content.DialogInterface;
import android.text.format.DateFormat;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.DateTimeException;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.zone.ZoneOffsetTransition;
import java.time.zone.ZoneRules;
import java.util.Arrays;
import org.bloodlang.ui.BloodView;

/** Tells the app about the phone's time zone, and lets the user choose a time with Android's own dialogs. */
final class Times {
    /** The same number as in shell.blood. */
    private static final int PICKED = 2;
    /** The first byte of the answer: nothing changes, the field is emptied, or it gets the seconds that follow. */
    private static final byte CLOSED = 0, CLEARED = 1, CHOSEN = 2;
    /** Enough until after 2200, where the clocks change twice a year. */
    private static final int MAX_CHANGES = 512;
    private static volatile Activity activity;
    private static volatile BloodView view;
    private static Dialog open; // used by the main thread only

    static void answerTo(Activity owner, BloodView asker) {
        activity = owner;
        view = asker;
    }

    static void stopAnswering(BloodView asker) {
        if (view != asker) return;
        if (open != null) open.dismiss(); // or Android would report a leaked window
        open = null;
        view = null;
        activity = null;
    }

    /**
     * bridge.c calls this and the method below. Returns when the clocks change in the phone's time zone, as pairs of the
     * moment in Unix seconds and how far local time is ahead of UTC from then on.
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

    /** `app` is the handle of the app that asks. Starts at the current time if the field `isEmpty`. */
    @SuppressWarnings("unused")
    private static void pick(long app, long seconds, boolean isEmpty, boolean canClear) {
        Activity owner = activity;
        BloodView asker = view;
        if (owner == null || asker == null) return;
        owner.runOnUiThread(() -> {
            if (owner.isFinishing() || owner.isDestroyed()) return;
            ZonedDateTime start;
            try {
                start = isEmpty ? ZonedDateTime.now() : at(seconds);
            } catch (DateTimeException e) {
                start = ZonedDateTime.now();
            }
            pickDate(owner, asker, app, start, canClear);
        });
    }

    private static void pickDate(Activity owner, BloodView asker, long app, ZonedDateTime start, boolean canClear) {
        DatePickerDialog dates = new DatePickerDialog(owner, (picker, year, month, day) ->
                pickTime(owner, asker, app, start, year, month + 1, day), start.getYear(), start.getMonthValue() - 1, start.getDayOfMonth());
        if (canClear) {
            dates.setButton(DialogInterface.BUTTON_NEUTRAL, "Clear", (dialog, which) -> answer(asker, app, CLEARED, 0));
        }
        dates.setOnCancelListener(dialog -> answer(asker, app, CLOSED, 0));
        show(dates);
    }

    private static void pickTime(Activity owner, BloodView asker, long app, ZonedDateTime start, int year, int month, int day) {
        TimePickerDialog times = new TimePickerDialog(owner, (picker, hour, minute) -> {
            // The seconds stay if the minute does, so that looking at a time doesn't change it.
            boolean isSame = hour == start.getHour() && minute == start.getMinute();
            LocalDateTime chosen = LocalDateTime.of(year, month, day, hour, minute, isSame ? start.getSecond() : 0);
            answer(asker, app, CHOSEN, chosen.atZone(start.getZone()).toEpochSecond());
        }, start.getHour(), start.getMinute(), DateFormat.is24HourFormat(owner));
        times.setOnCancelListener(dialog -> answer(asker, app, CLOSED, 0));
        show(times);
    }

    private static void show(Dialog dialog) {
        open = dialog;
        dialog.show();
    }

    private static void answer(BloodView asker, long app, byte what, long seconds) {
        asker.postEvent(PICKED, ByteBuffer.allocate(17).order(ByteOrder.LITTLE_ENDIAN).putLong(app).put(what).putLong(seconds).array());
    }

    private static ZonedDateTime at(long seconds) { return Instant.ofEpochSecond(seconds).atZone(ZoneId.systemDefault()); }

    private Times() {}
}
