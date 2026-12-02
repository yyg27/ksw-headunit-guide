package com.yyg.ksw.theme;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.StateListDrawable;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.function.Supplier;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * One screen: a tile per installed card colour overlay (plus the original red) and a switch for the car photo.
 * Made for the iDrive knob: turning (D-pad up/down from KSW) walks a yellow focus frame through the tiles in order,
 * pressing applies; touch works too.
 * Applying switches the overlay with `cmd overlay`, restarts the KSW launcher so it redraws, and goes home.
 * Each colour overlay carries its name (English and Turkish strings, so it follows the unit's language) and its colour
 * as meta-data "color", both set by overlay/cards/make.sh. The app's own texts are in res/values and res/values-tr.
 */
public class MainActivity extends Activity {
    static final String TARGET = "com.wits.ksw";
    static final String CARD_PREFIX = "com.yyg.ksw.card.";
    static final String CATEGORY = "com.yyg.ksw.card";
    static final String PHOTO = "com.yyg.ksw.carphoto";
    static final String RED = "";                      // the original: no colour overlay on
    static final Pattern LINE = Pattern.compile("^\\[([x ])\\] (\\S+)");

    static final int BG = Color.parseColor("#0b0d10");
    static final int TEXT = Color.parseColor("#e8ecf0");
    static final int DIM = Color.parseColor("#8a939c");
    static final int FOCUS = Color.parseColor("#f2d64b");
    static final int COLUMNS = 7;                       // 13 tiles in two rows, no scrolling on the 1280x480 screen

    @Override
    protected void onResume() {   // also runs right after onCreate, so this is the only place that draws
        super.onResume();
        new Thread(() -> {   // `cmd overlay list` starts a process: keep it off the UI thread
            Map<String, Boolean> overlays = parseOverlayList(run("cmd overlay list " + TARGET));
            runOnUiThread(() -> { if (!isFinishing()) render(overlays); });
        }).start();
    }

    /** KSW sends the knob's turn as D-pad up/down; in the grid that would jump rows, so walk the tiles in order. */
    @Override
    public boolean dispatchKeyEvent(KeyEvent e) {
        int c = e.getKeyCode();
        if (c != KeyEvent.KEYCODE_DPAD_DOWN && c != KeyEvent.KEYCODE_DPAD_UP) return super.dispatchKeyEvent(e);
        View f = getCurrentFocus();
        if (e.getAction() == KeyEvent.ACTION_DOWN && f != null) {
            View next = f.focusSearch(c == KeyEvent.KEYCODE_DPAD_DOWN ? View.FOCUS_FORWARD : View.FOCUS_BACKWARD);
            if (next != null) next.requestFocus();
        }
        return true;
    }

    private void render(Map<String, Boolean> overlays) {
        String current = RED;
        for (Map.Entry<String, Boolean> e : overlays.entrySet())
            if (e.getKey().startsWith(CARD_PREFIX) && e.getValue()) current = e.getKey();

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(BG);
        root.setPadding(dp(40), dp(28), dp(40), dp(28));

        root.addView(text(getString(R.string.title), 30, TEXT));
        root.addView(text(getString(R.string.subtitle), 16, DIM));

        GridLayout grid = new GridLayout(this);
        grid.setColumnCount(COLUMNS);
        grid.setPadding(0, dp(16), 0, dp(12));
        View focusFirst = tile(RED, Color.parseColor("#ff2a1a"), getString(R.string.original), current.equals(RED));
        grid.addView(focusFirst);
        PackageManager pm = getPackageManager();
        for (String pkg : overlays.keySet()) {
            if (!pkg.startsWith(CARD_PREFIX)) continue;
            try {
                ApplicationInfo ai = pm.getApplicationInfo(pkg, PackageManager.GET_META_DATA);
                View t = tile(pkg, colourOf(ai), pm.getApplicationLabel(ai).toString(), pkg.equals(current));
                grid.addView(t);
                if (pkg.equals(current)) focusFirst = t;
            } catch (PackageManager.NameNotFoundException ignored) {
                // listed by cmd overlay but gone by now: skip it
            }
        }
        root.addView(grid);

        if (overlays.containsKey(PHOTO)) {
            Switch photo = new Switch(this);
            photo.setText(getString(R.string.car_photo));
            photo.setTextColor(TEXT);
            photo.setTextSize(20);
            photo.setMinHeight(dp(56));
            photo.setFocusable(true);
            photo.setBackground(focusFrame(Color.TRANSPARENT));
            photo.setChecked(overlays.get(PHOTO));
            photo.setOnCheckedChangeListener((b, on) ->
                    apply(() -> "cmd overlay " + (on ? "enable " : "disable ") + PHOTO));
            root.addView(photo);
        }
        setContentView(root);
        focusFirst.requestFocus();                      // the knob starts on the colour that is on now
    }

    /** Transparent normally, a thick yellow frame while the knob is on it. */
    private StateListDrawable focusFrame(int fill) {
        GradientDrawable on = new GradientDrawable();
        on.setColor(fill);
        on.setCornerRadius(dp(12));
        on.setStroke(dp(4), FOCUS);
        GradientDrawable off = new GradientDrawable();
        off.setColor(fill);
        StateListDrawable d = new StateListDrawable();
        d.addState(new int[]{android.R.attr.state_focused}, on);
        d.addState(new int[]{}, off);
        return d;
    }

    private View tile(final String pkg, int colour, String name, boolean selected) {
        LinearLayout t = new LinearLayout(this);
        t.setOrientation(LinearLayout.VERTICAL);
        t.setGravity(Gravity.CENTER_HORIZONTAL);
        t.setPadding(dp(8), dp(8), dp(8), dp(8));
        t.setFocusable(true);
        t.setClickable(true);
        t.setBackground(focusFrame(Color.TRANSPARENT));

        View swatch = new View(this);
        GradientDrawable g = new GradientDrawable();
        g.setColor(colour);
        g.setCornerRadius(dp(10));
        if (selected) g.setStroke(dp(4), TEXT);
        swatch.setBackground(g);
        t.addView(swatch, new LinearLayout.LayoutParams(dp(150), dp(84)));

        TextView label = text((selected ? "✓ " : "") + name, 16, selected ? TEXT : DIM);
        label.setGravity(Gravity.CENTER);
        label.setWidth(dp(150));
        t.addView(label);

        t.setOnClickListener(v -> apply(() -> pkg.equals(RED) ? disableAllCards() : "cmd overlay enable-exclusive --category " + pkg));
        return t;
    }

    /** Runs the overlay command, then restarts the launcher so it loads the new images, and shows it. */
    private void apply(final Supplier<String> command) {   // built on the worker: red has to list the overlays first
        new Thread(() -> {
            run(command.get());
            run("am force-stop " + TARGET);
            runOnUiThread(() -> startActivity(new Intent(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)));
        }).start();
    }

    private String disableAllCards() {
        StringBuilder sb = new StringBuilder();
        for (Map.Entry<String, Boolean> e : parseOverlayList(run("cmd overlay list " + TARGET)).entrySet())
            if (e.getKey().startsWith(CARD_PREFIX) && e.getValue())
                sb.append(sb.length() == 0 ? "" : " ; ").append("cmd overlay disable ").append(e.getKey());
        return sb.length() == 0 ? "true" : sb.toString();
    }

    /** `cmd overlay list <target>` lines like "[x] com.yyg.ksw.card.orange" -> package : enabled. Pure, testable. */
    static Map<String, Boolean> parseOverlayList(String out) {
        Map<String, Boolean> m = new LinkedHashMap<>();
        for (String line : out.split("\n")) {
            Matcher x = LINE.matcher(line.trim());
            if (x.find()) m.put(x.group(2), x.group(1).equals("x"));
        }
        return m;
    }

    /** The overlay's meta-data "color": aapt stores "#rrggbb" as a colour int; grey if it is missing. */
    static int colourOf(ApplicationInfo ai) {
        Object c = ai.metaData == null ? null : ai.metaData.get("color");
        if (c instanceof Integer) return (Integer) c;
        if (c instanceof String) {
            try {
                return Color.parseColor((String) c);
            } catch (IllegalArgumentException ignored) {
                // fall through to grey
            }
        }
        return Color.GRAY;
    }

    /** Runs a shell command as this app (its privileged permissions apply) and returns stdout. */
    static String run(String command) {
        StringBuilder out = new StringBuilder();
        try {
            Process p = new ProcessBuilder("/system/bin/sh", "-c", command).redirectErrorStream(true).start();
            try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()))) {
                for (String line; (line = r.readLine()) != null; ) out.append(line).append('\n');
            }
            p.waitFor();
        } catch (Exception e) {
            out.append(e);
        }
        return out.toString();
    }

    private TextView text(String s, int sp, int color) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(color);
        return t;
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}
