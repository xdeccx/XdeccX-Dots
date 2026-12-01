.pragma library

// Pure helpers for the terminal-style clock.
// No Qt/QML APIs are used here so the logic can be exercised with plain JS.

var WEEKDAYS = [
    "sunday",
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday"
];

var BACKSPACE_INTERVAL = 40;
var FIRST_INSERT_AT = 120;
var INSERT_INTERVAL = 50;
var MIN_FINISH_AT = 220;

function pad2(n) {
    var value = Math.floor(Number(n));
    if (!isFinite(value)) {
        value = 0;
    }
    if (value < 0) {
        value = 0;
    }
    return String(value).padStart(2, "0");
}

function weekdayLower(date) {
    if (!date) {
        return "";
    }
    return WEEKDAYS[date.getDay()] || "";
}

function dayNumber(date) {
    if (!date) {
        return "00";
    }
    return pad2(date.getDate());
}

function diffDigits(oldText, newText) {
    var oldStr = oldText === undefined || oldText === null ? "" : String(oldText);
    var newStr = newText === undefined || newText === null ? "" : String(newText);

    var prefix = 0;
    while (prefix < oldStr.length
           && prefix < newStr.length
           && oldStr.charAt(prefix) === newStr.charAt(prefix)) {
        prefix += 1;
    }

    return {
        deleteCount: oldStr.length - prefix,
        insertText: newStr.slice(prefix)
    };
}

function buildTimeline(deleteCount, insertText) {
    var deletes = Math.max(0, Math.min(2, Math.floor(Number(deleteCount) || 0)));
    var inserts = insertText === undefined || insertText === null ? "" : String(insertText);

    var steps = [];

    if (deletes === 0 && inserts.length === 0) {
        return steps;
    }

    for (var d = 0; d < deletes; d += 1) {
        steps.push({ at: d * BACKSPACE_INTERVAL, op: "delete" });
    }

    var lastInsertAt = -1;
    for (var i = 0; i < inserts.length; i += 1) {
        lastInsertAt = FIRST_INSERT_AT + i * INSERT_INTERVAL;
        steps.push({ at: lastInsertAt, op: "insert", char: inserts.charAt(i) });
    }

    var finishAt = MIN_FINISH_AT;
    if (lastInsertAt + INSERT_INTERVAL > finishAt) {
        finishAt = lastInsertAt + INSERT_INTERVAL;
    }
    if (deletes > 0 && (deletes - 1) * BACKSPACE_INTERVAL + BACKSPACE_INTERVAL > finishAt) {
        finishAt = (deletes - 1) * BACKSPACE_INTERVAL + BACKSPACE_INTERVAL;
    }

    steps.push({ at: finishAt, op: "finish" });

    return steps;
}

function nextSecondDelay(now) {
    var date = now || new Date();
    return Math.max(1, 1000 - date.getMilliseconds());
}

function formatTimeParts(date) {
    var value = date || new Date();
    return {
        hoursMinutes: pad2(value.getHours()) + ":" + pad2(value.getMinutes()),
        seconds: pad2(value.getSeconds())
    };
}
