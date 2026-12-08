package com.yyg.ksw.theme;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Plain Java (no Android classes), so build.sh can test it on the laptop. */
final class OverlayList {
    private static final Pattern LINE = Pattern.compile("^\\[([x ])\\] (\\S+)");

    /** `cmd overlay list <target>` lines like "[x] com.yyg.ksw.card.orange" -> package : enabled. */
    static Map<String, Boolean> parse(String out) {
        Map<String, Boolean> m = new LinkedHashMap<>();
        for (String line : out.split("\n")) {
            Matcher x = LINE.matcher(line.trim());
            if (x.find()) m.put(x.group(2), x.group(1).equals("x"));
        }
        return m;
    }
}
