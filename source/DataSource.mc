using Toybox.ActivityMonitor;
using Toybox.Complications;
import Toybox.Lang;

// Reads the bottom-field data on demand: once per minute from the view and, in active mode, after a Complications
// notification. Steps, distance and the notification count are read only in that minute refresh. Body Battery and
// heart rate are always read from the system complication; the single subscription only signals changes. It exists
// only between start() and stop(), so in low-power mode no notification runs any code between the minute updates.
class DataSource {
    const PLACEHOLDER = "--";

    hidden var mActive = false;
    hidden var mField = Config.FIELD_NONE;
    hidden var mId = null;
    hidden var mSubscribed = false;
    hidden var mRegistered = false;
    hidden var mChanged = false;

    function initialize() {
    }

    // Selects the displayed field; re-subscribes only when it changes while notifications are active.
    function setField(field) as Void {
        if (field == mField) {
            return;
        }
        unsubscribe();
        mField = field;
        mChanged = false;
        mId = null;
        if (field == Config.FIELD_BODY_BATTERY) {
            mId = new Complications.Id(Complications.COMPLICATION_TYPE_BODY_BATTERY);
        } else if (field == Config.FIELD_HEART_RATE) {
            mId = new Complications.Id(Complications.COMPLICATION_TYPE_HEART_RATE);
        }
        if (mActive) {
            subscribe();
        }
    }

    function start() as Void {
        if (mActive) {
            return;
        }
        mActive = true;
        subscribe();
    }

    function stop() as Void {
        mActive = false;
        unsubscribe();
    }

    // True once if a subscribed value changed since the last call.
    function takeChanged() as Boolean {
        var changed = mChanged;
        mChanged = false;
        return changed;
    }

    // Complication change callback: only marks the value as changed; no drawing and no polling.
    function onComplicationChanged(id as Complications.Id) as Void {
        mChanged = true;
    }

    // Returns the display text of a field; PLACEHOLDER when the data is unavailable. The device settings are needed
    // only for the notification count, which is read only in the minute refresh.
    function valueText(field, deviceSettings, statute, decSep, thouSep) as String {
        if (field == Config.FIELD_STEPS) {
            var steps = null;
            try {
                steps = ActivityMonitor.getInfo().steps;
            } catch (ex) {
                steps = null;
            }
            if (steps instanceof Lang.Number && steps >= 0) {
                return groupDigits(steps, thouSep);
            }
            return PLACEHOLDER;
        }
        if (field == Config.FIELD_DISTANCE) {
            return distanceText(statute, decSep, thouSep);
        }
        if (field == Config.FIELD_NOTIFICATIONS) {
            var count = deviceSettings == null ? null : deviceSettings.notificationCount;
            if (count instanceof Lang.Number && count >= 0) {
                return count.toString();
            }
            return PLACEHOLDER;
        }
        if (field == Config.FIELD_BODY_BATTERY || field == Config.FIELD_HEART_RATE) {
            var value = readValue();
            if (value != null) {
                return value.toString();
            }
        }
        return PLACEHOLDER;
    }

    // Two decimals below 10, one decimal below 100, whole units above. The tier is chosen after
    // rounding, so 9.996 becomes "10.0" and 99.96 becomes "100" instead of overflowing the format.
    hidden function distanceText(statute, decSep, thouSep) as String {
        var cm = null;
        try {
            cm = ActivityMonitor.getInfo().distance;
        } catch (ex) {
            cm = null;
        }
        if (!(cm instanceof Lang.Number) || cm < 0) {
            return PLACEHOLDER;
        }
        var d = statute ? cm / 160934.4 : cm / 100000.0;
        var v = (d * 100 + 0.5).toNumber();
        if (v < 1000) {
            return (v / 100).toString() + decSep + (v % 100).format("%02d");
        }
        v = (d * 10 + 0.5).toNumber();
        if (v < 1000) {
            return (v / 10).toString() + decSep + (v % 10).toString();
        }
        return groupDigits((d + 0.5).toNumber(), thouSep);
    }

    hidden function groupDigits(n, sep) as String {
        var s = n.toString();
        var len = s.length();
        if (len <= 3) {
            return s;
        }
        var first = len % 3;
        var out = "";
        if (first > 0) {
            out = s.substring(0, first);
        }
        for (var i = first; i < len; i += 3) {
            if (out.length() > 0) {
                out += sep;
            }
            out += s.substring(i, i + 3);
        }
        return out;
    }

    hidden function subscribe() as Void {
        if (mId == null) {
            return;
        }
        try {
            Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
            mRegistered = true;
            mSubscribed = Complications.subscribeToUpdates(mId);
        } catch (ex) {
            // Provider unavailable or too many subscriptions: the value is still read once per minute.
            mSubscribed = false;
        }
        mChanged = true;
    }

    hidden function unsubscribe() as Void {
        if (mSubscribed) {
            try {
                Complications.unsubscribeFromUpdates(mId);
            } catch (ex) {
                // Nothing to release.
            }
            mSubscribed = false;
        }
        if (mRegistered) {
            try {
                Complications.registerComplicationChangeCallback(null);
            } catch (ex) {
                // Nothing to release.
            }
            mRegistered = false;
        }
    }

    // Returns the current valid Number or null; null is never shown as zero.
    hidden function readValue() {
        if (mId == null) {
            return null;
        }
        try {
            var v = Complications.getComplication(mId).value;
            if (v instanceof Lang.Float) {
                v = v.toNumber();
            }
            if (v instanceof Lang.Number) {
                if (mField == Config.FIELD_BODY_BATTERY) {
                    if (v >= 0 && v <= 100) {
                        return v;
                    }
                } else if (v > 0 && v < 255) {
                    return v;
                }
            }
        } catch (ex) {
            // Provider absent: fall through to null.
        }
        return null;
    }
}
