.pragma library

var fontFamily = "SF Pro Text";
var monoFamily = "SF Mono";
var titleSize = 13;
var bodySize = 12;
var captionSize = 11;
var panelTextSize = 12;

var green = "#34c759";
var amber = "#ff9f0a";
var red = "#ff3b30";

function statusColor(percent, warningThreshold, criticalThreshold) {
    var p = Number(percent);
    if (isNaN(p)) {
        return green;
    }
    if (p <= Number(criticalThreshold)) {
        return red;
    }
    if (p <= Number(warningThreshold)) {
        return amber;
    }
    return green;
}

function formatRelativeReset(isoStr, nowMs) {
    if (!isoStr) {
        return "";
    }
    var target = Date.parse(isoStr);
    if (isNaN(target)) {
        return "";
    }
    var diffSec = Math.floor((target - nowMs) / 1000);
    if (diffSec <= 0) {
        return "Refreshing soon";
    }
    var days = Math.floor(diffSec / 86400);
    var hours = Math.floor((diffSec % 86400) / 3600);
    var mins = Math.floor((diffSec % 3600) / 60);
    if (days > 0) {
        return days + "d " + hours + "h";
    }
    if (hours > 0) {
        return hours + "h " + mins + "m";
    }
    return Math.max(1, mins) + "m";
}

function formatClockReset(isoStr, nowMs) {
    if (!isoStr) {
        return "";
    }
    var target = Date.parse(isoStr);
    if (isNaN(target)) {
        return "";
    }
    var dt = new Date(target);
    var now = new Date(nowMs);
    var sameDay = dt.getFullYear() === now.getFullYear()
        && dt.getMonth() === now.getMonth()
        && dt.getDate() === now.getDate();
    if (sameDay) {
        return Qt.formatDateTime(dt, "HH:mm");
    }
    return Qt.formatDateTime(dt, "MMM d, HH:mm");
}

function formatReset(isoStr, formatMode, nowMs) {
    if (!isoStr) {
        return "";
    }
    var rel = formatRelativeReset(isoStr, nowMs);
    var clk = formatClockReset(isoStr, nowMs);
    if (!rel && !clk) {
        return "";
    }
    if (formatMode === "clock") {
        return clk ? "Resets " + clk : "";
    }
    if (formatMode === "both") {
        if (rel === "Refreshing soon") {
            return rel;
        }
        return rel && clk ? "Resets in " + rel + " (" + clk + ")" : (rel || clk);
    }
    if (rel === "Refreshing soon") {
        return rel;
    }
    return rel ? "Resets in " + rel : "";
}

function formatUpdatedAgo(fetchedAtMs, nowMs) {
    if (!fetchedAtMs || fetchedAtMs <= 0) {
        return "Not synced";
    }
    var diffSec = Math.max(0, Math.floor((nowMs - fetchedAtMs) / 1000));
    if (diffSec < 45) {
        return "Updated just now";
    }
    var mins = Math.floor(diffSec / 60);
    if (mins < 60) {
        return "Updated " + mins + "m ago";
    }
    var hours = Math.floor(mins / 60);
    if (hours < 24) {
        return "Updated " + hours + "h ago";
    }
    var days = Math.floor(hours / 24);
    return "Updated " + days + "d ago";
}

function findBucket(group, windowKey) {
    if (!group || !group.buckets) {
        return null;
    }
    for (var i = 0; i < group.buckets.length; i++) {
        if (group.buckets[i].window === windowKey) {
            return group.buckets[i];
        }
    }
    return null;
}

function groupLowestPercent(group) {
    if (!group || !group.buckets || group.buckets.length === 0) {
        return 100;
    }
    var minVal = 100;
    for (var i = 0; i < group.buckets.length; i++) {
        var p = Number(group.buckets[i].percent);
        if (!isNaN(p) && p < minVal) {
            minVal = p;
        }
    }
    return minVal;
}

function pickPrimaryMetric(groups, metricKey) {
    if (!groups || groups.length === 0) {
        return { percent: -1, hasValue: false, label: "AI Quota" };
    }
    var candidates = [];
    for (var i = 0; i < groups.length; i++) {
        var g = groups[i];
        var gName = (g.name || "").toLowerCase();
        var isGemini = gName.indexOf("gemini") === 0;
        var isClaude = gName.indexOf("claude") === 0;
        var buckets = g.buckets || [];
        for (var j = 0; j < buckets.length; j++) {
            var b = buckets[j];
            var p = Number(b.percent);
            if (isNaN(p)) {
                continue;
            }
            var w = b.window || "";
            var matches = false;
            if (metricKey === "lowest") {
                matches = true;
            } else if (metricKey === "5h" && w === "5h") {
                matches = true;
            } else if (metricKey === "weekly" && w === "weekly") {
                matches = true;
            } else if (metricKey === "gemini_5h" && isGemini && w === "5h") {
                matches = true;
            } else if (metricKey === "gemini_weekly" && isGemini && w === "weekly") {
                matches = true;
            } else if (metricKey === "claude_5h" && isClaude && w === "5h") {
                matches = true;
            } else if (metricKey === "claude_weekly" && isClaude && w === "weekly") {
                matches = true;
            }
            if (matches) {
                candidates.push({
                    percent: p,
                    label: (g.short_name || g.name) + " " + (w === "5h" ? "5h" : "Weekly")
                });
            }
        }
    }
    if (candidates.length === 0) {
        return pickPrimaryMetric(groups, "lowest");
    }
    var best = candidates[0];
    for (var k = 1; k < candidates.length; k++) {
        if (candidates[k].percent < best.percent) {
            best = candidates[k];
        }
    }
    return { percent: best.percent, hasValue: true, label: best.label };
}

function pickWindowPair(groups, scope) {
    if (!groups || groups.length === 0) {
        return {
            hasFiveHour: false,
            fiveHourPercent: 0,
            hasWeekly: false,
            weeklyPercent: 0,
            lowestPercent: -1
        };
    }
    var has5h = false;
    var min5h = 100;
    var hasWk = false;
    var minWk = 100;

    for (var i = 0; i < groups.length; i++) {
        var g = groups[i];
        var gName = (g.name || "").toLowerCase();
        if (scope === "gemini" && gName.indexOf("gemini") !== 0) {
            continue;
        }
        if (scope === "claude" && gName.indexOf("claude") !== 0) {
            continue;
        }
        var b5 = findBucket(g, "5h");
        if (b5 && !isNaN(Number(b5.percent))) {
            var p5 = Number(b5.percent);
            if (!has5h || p5 < min5h) {
                min5h = p5;
                has5h = true;
            }
        }
        var bW = findBucket(g, "weekly");
        if (bW && !isNaN(Number(bW.percent))) {
            var pW = Number(bW.percent);
            if (!hasWk || pW < minWk) {
                minWk = pW;
                hasWk = true;
            }
        }
    }

    if (!has5h && !hasWk && scope && scope !== "lowest") {
        return pickWindowPair(groups, "lowest");
    }

    var lowest = -1;
    if (has5h && hasWk) {
        lowest = Math.min(min5h, minWk);
    } else if (has5h) {
        lowest = min5h;
    } else if (hasWk) {
        lowest = minWk;
    }

    return {
        hasFiveHour: has5h,
        fiveHourPercent: has5h ? min5h : 0,
        hasWeekly: hasWk,
        weeklyPercent: hasWk ? minWk : 0,
        lowestPercent: lowest
    };
}

function buildTooltipSummary(groups) {
    if (!groups || groups.length === 0) {
        return "AI Quota — No data yet";
    }
    var parts = [];
    for (var i = 0; i < groups.length; i++) {
        var g = groups[i];
        var b5 = findBucket(g, "5h");
        var bW = findBucket(g, "weekly");
        var segs = [];
        if (b5) {
            segs.push(b5.percent + "% (5h)");
        }
        if (bW) {
            segs.push(bW.percent + "% (Wk)");
        }
        if (segs.length > 0) {
            parts.push((g.short_name || g.name) + ": " + segs.join(" · "));
        }
    }
    return parts.length > 0 ? "AI Quota\n" + parts.join("\n") : "AI Quota";
}
