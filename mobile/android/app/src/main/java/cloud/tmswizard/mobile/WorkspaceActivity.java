package cloud.tmswizard.mobile;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.widget.Toast;
import com.google.androidbrowserhelper.trusted.LauncherActivity;

public final class WorkspaceActivity extends Activity {
    private boolean openingWorkspace;
    private View driverButton;
    private View warehouseButton;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.workspace_picker);
        View picker = findViewById(R.id.workspace_picker);
        applySafeArea(picker);
        driverButton = findViewById(R.id.open_driver);
        warehouseButton = findViewById(R.id.open_warehouse);
        driverButton.setOnClickListener(view -> open("/driver/dashboard"));
        warehouseButton.setOnClickListener(view -> open("/warehouse"));
    }

    private void applySafeArea(View picker) {
        // Target SDK 36 enforces edge-to-edge on recent Android versions.
        // Preserve the original layout padding when insets are redispatched.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            int left = picker.getPaddingLeft();
            int top = picker.getPaddingTop();
            int right = picker.getPaddingRight();
            int bottom = picker.getPaddingBottom();
            picker.setFitsSystemWindows(false);
            picker.setOnApplyWindowInsetsListener((view, windowInsets) -> {
                Insets safe = windowInsets.getInsets(
                    WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                view.setPadding(left + safe.left, top + safe.top,
                    right + safe.right, bottom + safe.bottom);
                return windowInsets;
            });
            picker.requestApplyInsets();
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        setOpeningWorkspace(false);
    }

    private void setOpeningWorkspace(boolean opening) {
        openingWorkspace = opening;
        if (driverButton != null) driverButton.setEnabled(!opening);
        if (warehouseButton != null) warehouseButton.setEnabled(!opening);
    }

    static boolean mayOpenWorkspace(String applicationId, String origin) {
        if ("cloud.tmswizard.mobile".equals(applicationId)) {
            return "https://tmswizard.cloud".equals(origin);
        }
        if (!"cloud.tmswizard.mobile.isolated".equals(applicationId) || origin == null ||
                !origin.matches("https://[a-z0-9-]+(?:\\.[a-z0-9-]+)+")) return false;
        String host = origin.substring("https://".length());
        return !host.equals("tms-isolated.invalid") && !host.equals("tmswizard.cloud") &&
                !host.endsWith(".tmswizard.cloud");
    }

    private void open(String path) {
        // The picker only selects an entry route. The server grants workspace access.
        // Do not launch a second browser activity on rapid taps.
        if (openingWorkspace) return;
        // Fail closed if the installed package and configured origin do not agree.
        if (!mayOpenWorkspace(getPackageName(), BuildConfig.WORKSPACE_ORIGIN)) {
            Toast.makeText(this, "TMS environment not configured correctly.", Toast.LENGTH_LONG).show();
            return;
        }
        setOpeningWorkspace(true);
        Intent intent = new Intent(this, LauncherActivity.class);
        intent.setData(Uri.parse(BuildConfig.WORKSPACE_ORIGIN + path));
        try {
            startActivity(intent);
        } catch (ActivityNotFoundException | SecurityException exception) {
            setOpeningWorkspace(false);
            Toast.makeText(this, "Unable to open TMS. Please try again.",
                Toast.LENGTH_LONG).show();
        }
    }
}
