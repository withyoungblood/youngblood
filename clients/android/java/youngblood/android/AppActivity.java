package youngblood.android;

import android.app.Activity;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.graphics.Insets;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.view.accessibility.AccessibilityEvent;
import android.widget.FrameLayout;
import org.bloodlang.ui.BloodView;

/**
 * The whole app is one view, which Blood draws. The app's manifest names this class, and gives the address of its
 * server as `youngblood.server`.
 */
public final class AppActivity extends Activity {
    private BloodView view;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        Vault.open(this);
        Web.server = server();
        System.loadLibrary("app"); // does nothing the second time
        view = new BloodView(this);
        view.setDarkStatusBarIcons(false);
        view.setAccessibilityDelegate(new WholePageChanges());
        Requests.answerTo(view);
        Live.answerTo(view);
        Times.answerTo(this, view);
        FrameLayout frame = new FrameLayout(this);
        frame.addView(view);
        frame.setOnApplyWindowInsetsListener(AppActivity::keepClear);
        setContentView(frame);
        if (Build.VERSION.SDK_INT >= 30) getWindow().setDecorFitsSystemWindows(false);
    }

    @Override protected void onStart() {
        super.onStart();
        Live.setOnScreen(true);
    }

    @Override protected void onStop() {
        Live.setOnScreen(false);
        super.onStop();
    }

    @Override protected void onDestroy() {
        Requests.stopAnswering(view);
        Live.stopAnswering(view);
        Times.stopAnswering(view);
        super.onDestroy();
    }

    /** Fails rather than guess, because a guess could send a password to the wrong server. */
    private String server() {
        try {
            ApplicationInfo app = getPackageManager().getApplicationInfo(getPackageName(), PackageManager.GET_META_DATA);
            String address = app.metaData == null ? null : app.metaData.getString("youngblood.server");
            if (address == null || address.isEmpty()) throw new IllegalStateException("AndroidManifest.xml has no youngblood.server");
            return address;
        } catch (PackageManager.NameNotFoundException e) {
            throw new IllegalStateException(e);
        }
    }

    /**
     * Blood says that the page changed, but not that the parts inside its parts did. Without that, Android goes on
     * describing the old page to a screen reader.
     */
    private static final class WholePageChanges extends View.AccessibilityDelegate {
        @Override public void onInitializeAccessibilityEvent(View host, AccessibilityEvent event) {
            super.onInitializeAccessibilityEvent(host, event);
            if (event.getEventType() == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
                event.setContentChangeTypes(event.getContentChangeTypes() | AccessibilityEvent.CONTENT_CHANGE_TYPE_SUBTREE);
            }
        }
    }

    /** Keeps the page clear of the status bar, the camera, the navigation bar and the keyboard. */
    private static WindowInsets keepClear(View frame, WindowInsets insets) {
        if (Build.VERSION.SDK_INT >= 30) {
            Insets edges = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
            frame.setPadding(edges.left, edges.top, edges.right, edges.bottom);
        } else {
            frame.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                    insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
        }
        return insets;
    }
}
