package com.yyg.ksw.theme;

import java.util.Map;

/** Run by build.sh: a failed check stops the build. Sample in the unit's Android 10 format. */
public class OverlayListTest {
    public static void main(String[] args) {
        Map<String, Boolean> m = OverlayList.parse(
                "com.wits.ksw\n[x] com.yyg.ksw.overlay\n[ ] com.yyg.ksw.card.orange\r\n    [x] com.yyg.ksw.card.emerald\n--- com.other\n");
        check(m.size() == 3, "three overlays, got " + m);
        check(m.get("com.yyg.ksw.overlay"), "launcher overlay on");
        check(!m.get("com.yyg.ksw.card.orange"), "orange off");
        check(m.get("com.yyg.ksw.card.emerald"), "emerald on (indent and CR ignored)");
        check(OverlayList.parse("").isEmpty(), "empty output");
        System.out.println("OverlayList test OK");
    }

    static void check(boolean ok, String what) {
        if (!ok) throw new AssertionError(what);
    }
}
