using Toybox.Graphics;
import Toybox.Lang;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

// Minimal digital watch face: date, time with seconds, one data field and a battery ring.
//
// Update model: the system calls onUpdate() every second in active (high-power) mode and once per minute in low-power
// mode. Seconds are shown only in active mode; there are no partial updates, so no code runs between the minutes in
// low-power mode. The platform does not guarantee that the display content survives between updates, therefore every
// update draws the complete face. Everything else is computed only when its input changes: data once per minute and
// positions when a text, a setting or the display size changes.
// The time uses a fixed digit grid like a classic digital watch: every digit has its own cell and the
// grid depends only on the seconds setting, so neither the time nor the divider lines ever move.
// Supported displays (280x280 and 260x260) share the same pixel density, so fonts and gaps keep the same
// pixel sizes everywhere; only the center and the ring radius follow the display size (see onLayout).
class FaceView extends WatchUi.WatchFace {
    // Vertical gap (px) between the flat digit edges of the time and the divider lines.
    const LINE_GAP = 12;
    // Gap (px) between the minutes cell and the seconds cell.
    const SEC_GAP = 3;
    // Gap (px) between the day number ink and the weekday/month labels.
    const DATE_GAP = 6;
    // Gap (px) between the lower divider line and the label's cap top.
    const LABEL_TOP_GAP = 9;
    // Gap (px) between the label baseline and the value's flat top.
    const LABEL_VALUE_GAP = 7;
    const RING_WIDTH = 4;
    const RING_MARGIN = 4;

    hidden var mSettings as AppSettings;
    hidden var mData;
    hidden var mSeenRevision = -1;

    hidden var mTimeFont = null;
    hidden var mDayFont = null;
    hidden var mSmallFont = null;
    hidden var mLabelFont = null;
    hidden var mDigits as Array<String> = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"];

    // Colors and options copied from the settings in applySettings().
    hidden var mPrimary = 0x00FF00;
    hidden var mSecondary = 0xFFFFFF;
    hidden var mTertiary = 0xAAAAAA;
    hidden var mBackground = 0x000000;
    hidden var mTrack = 0x555555;
    hidden var mShowRing = true;
    hidden var mShowSeconds = true;
    hidden var mField = Config.FIELD_STEPS;

    // A watch face starts in active mode; the system reports every later change (see setActive).
    hidden var mActive = true;

    // Cached data (updated once per minute).
    hidden var mStamp = -1;
    hidden var mDateKey = -1;
    hidden var mLabelKey = -1;
    hidden var mHourStr = "";
    hidden var mMinStr = "";
    hidden var mDay = 1;
    hidden var mDayStr = "";
    hidden var mWeekdayStr = "";
    hidden var mMonthStr = "";
    hidden var mFieldLabel = "";
    hidden var mFieldValue = "";
    hidden var mStatute = false;
    hidden var mDecSep = ".";
    hidden var mThouSep = ",";
    hidden var mBatteryPct = 0;
    // End angle (degrees, 0 = 3 o'clock) of the remaining capacity in the battery ring.
    hidden var mRingEnd = 90;

    // Cached layout (absolute pixel positions).
    hidden var mCx = 0;
    hidden var mCy = 0;
    hidden var mRingRadius = 0;
    hidden var mTopLineY = 0;
    hidden var mBottomLineY = 0;
    hidden var mLineX = 0;
    hidden var mLineW = 0;
    hidden var mTimeX = 0;
    hidden var mTimeY = 0;
    hidden var mMinX = 0;
    hidden var mSecX = 0;
    hidden var mSecY = 0;
    hidden var mDayX = 0;
    hidden var mDayY = 0;
    hidden var mLabelsX = 0;
    hidden var mWeekdayY = 0;
    hidden var mMonthY = 0;
    hidden var mLabelX = 0;
    hidden var mLabelY = 0;
    hidden var mValueX = 0;
    hidden var mValueY = 0;

    function initialize(settings as AppSettings) {
        WatchFace.initialize();
        mSettings = settings;
        mData = new DataSource();
    }

    // Loads the fonts and computes the positions that depend only on the display size and the font metrics.
    function onLayout(dc) as Void {
        if (mTimeFont == null) {
            mTimeFont = WatchUi.loadResource(Rez.Fonts.TimeFont);
            mDayFont = WatchUi.loadResource(Rez.Fonts.DayFont);
            mSmallFont = WatchUi.loadResource(Rez.Fonts.SmallFont);
            mLabelFont = WatchUi.loadResource(Rez.Fonts.LabelFont);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        mCx = w / 2;
        mCy = h / 2;
        mRingRadius = (w < h ? w : h) / 2 - RING_MARGIN;

        // Equal gaps above and below the flat digit edges of the time; the seconds share its flat top.
        var flatTop = mCy - FontData.TIME_FLAT_H / 2;
        mTopLineY = flatTop - LINE_GAP - 1;
        mBottomLineY = flatTop + FontData.TIME_FLAT_H + LINE_GAP;
        mTimeY = flatTop - FontData.TIME_FLAT_TOP;
        mSecY = flatTop - FontData.SMALL_FLAT_TOP;

        // The weekday cap top sits on the day digit top and the month baseline on the digit baseline (fixed font
        // metrics, independent of accents and descenders).
        var dayBottom = mTopLineY - LINE_GAP;
        var dayTop = dayBottom - FontData.DAY_FLAT_H;
        mDayY = dayTop - FontData.DAY_FLAT_TOP;
        mWeekdayY = dayTop - FontData.LABEL_CAP_TOP;
        mMonthY = dayBottom - FontData.LABEL_BASE;

        var baseline = mBottomLineY + 1 + LABEL_TOP_GAP + FontData.LABEL_CAP_H;
        mLabelY = baseline - FontData.LABEL_BASE;
        mValueY = baseline + LABEL_VALUE_GAP - FontData.SMALL_FLAT_TOP;

        // The remaining positions are computed with the settings and data on the next update.
        mSeenRevision = -1;
    }

    function onShow() as Void {
        if (mActive) {
            mData.start();
        }
        // Refresh minute data on the first update after returning to the face.
        mStamp = -1;
    }

    function onHide() as Void {
        mData.stop();
    }

    function onEnterSleep() as Void {
        mData.stop();
        setActive(false);
    }

    function onExitSleep() as Void {
        mData.start();
        setActive(true);
    }

    // Requests one update per mode change, only to show or hide the seconds without delay.
    hidden function setActive(active) as Void {
        mActive = active;
        if (mShowSeconds) {
            WatchUi.requestUpdate();
        }
    }

    // Releases the Complications subscription (application stop).
    function releaseData() as Void {
        mData.stop();
    }

    function onUpdate(dc) as Void {
        if (mSeenRevision != mSettings.revision) {
            applySettings();
        }

        var clock = System.getClockTime();
        var stamp = clock.hour * 60 + clock.min;
        if (stamp != mStamp) {
            mStamp = stamp;
            refreshMinute(dc, clock);
        } else if (mData.takeChanged()) {
            refreshValue(dc, null);
        }
        draw(dc, clock.sec);
    }

    hidden function applySettings() as Void {
        mSeenRevision = mSettings.revision;
        var p = mSettings.palette;
        mPrimary = p[Config.ROLE_PRIMARY];
        mSecondary = p[Config.ROLE_SECONDARY];
        mTertiary = p[Config.ROLE_TERTIARY];
        mBackground = p[Config.ROLE_BACKGROUND];
        mTrack = p[Config.ROLE_TRACK];
        mShowRing = mSettings.showRing;
        mShowSeconds = mSettings.showSeconds;
        mField = mSettings.bottomField;
        mData.setField(mField);
        layoutTime();

        // Force a full data and layout refresh on the current frame.
        mStamp = -1;
        mDateKey = -1;
        mLabelKey = -1;
        mFieldValue = null;
    }

    hidden function loadString(id) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Once-per-minute refresh of time strings, date, battery and the data field.
    hidden function refreshMinute(dc, clock) as Void {
        var ds = System.getDeviceSettings();
        mStatute = ds.distanceUnits == System.UNIT_STATUTE;

        // Hours always use both fixed cells with a leading zero, in 24-hour and 12-hour mode.
        var h = clock.hour;
        if (!ds.is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        mHourStr = h.format("%02d") + ":";
        mMinStr = clock.min.format("%02d");

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var month = info.month as Number;
        var key = month * 10000 + info.day * 10 + info.day_of_week;
        if (key != mDateKey) {
            mDateKey = key;
            mDay = info.day;
            mDayStr = mDay.toString();
            mWeekdayStr = loadString(weekdayId(info.day_of_week));
            mMonthStr = loadString(monthId(month));
            mDecSep = loadString(Rez.Strings.DecSep);
            mThouSep = mDecSep.equals(",") ? " " : ",";
            layoutDate(dc);
        }

        // The label depends only on the field and the distance unit; it is not reloaded every minute.
        var labelKey = mField * 2 + (mStatute ? 1 : 0);
        if (labelKey != mLabelKey) {
            mLabelKey = labelKey;
            mFieldLabel = mField == Config.FIELD_NONE ? "" : loadString(fieldLabelId(mField, mStatute));
            mLabelX = mCx - dc.getTextWidthInPixels(mFieldLabel, mLabelFont) / 2;
        }

        if (mShowRing) {
            var pct = (System.getSystemStats().battery + 0.5).toNumber();
            if (pct < 0) {
                pct = 0;
            } else if (pct > 100) {
                pct = 100;
            }
            mBatteryPct = pct;
            mRingEnd = (90 + pct * 18 / 5) % 360;
        }

        refreshValue(dc, ds);
        mData.takeChanged();
    }

    // The value is centered by its advance width; the position changes only with the text.
    hidden function refreshValue(dc, deviceSettings) as Void {
        var value = "";
        if (mField != Config.FIELD_NONE) {
            value = mData.valueText(mField, deviceSettings, mStatute, mDecSep, mThouSep);
        }
        if (!value.equals(mFieldValue)) {
            mFieldValue = value;
            mValueX = mCx - dc.getTextWidthInPixels(value, mSmallFont) / 2;
        }
    }

    hidden function weekdayId(dow) {
        switch (dow) {
            case 1:
                return Rez.Strings.Wd1;
            case 2:
                return Rez.Strings.Wd2;
            case 3:
                return Rez.Strings.Wd3;
            case 4:
                return Rez.Strings.Wd4;
            case 5:
                return Rez.Strings.Wd5;
            case 6:
                return Rez.Strings.Wd6;
            default:
                return Rez.Strings.Wd7;
        }
    }

    hidden function monthId(month) {
        switch (month) {
            case 1:
                return Rez.Strings.Mo1;
            case 2:
                return Rez.Strings.Mo2;
            case 3:
                return Rez.Strings.Mo3;
            case 4:
                return Rez.Strings.Mo4;
            case 5:
                return Rez.Strings.Mo5;
            case 6:
                return Rez.Strings.Mo6;
            case 7:
                return Rez.Strings.Mo7;
            case 8:
                return Rez.Strings.Mo8;
            case 9:
                return Rez.Strings.Mo9;
            case 10:
                return Rez.Strings.Mo10;
            case 11:
                return Rez.Strings.Mo11;
            default:
                return Rez.Strings.Mo12;
        }
    }

    hidden function fieldLabelId(field, statute) {
        switch (field) {
            case Config.FIELD_BODY_BATTERY:
                return Rez.Strings.FldBodyBattery;
            case Config.FIELD_HEART_RATE:
                return Rez.Strings.FldHeartRate;
            case Config.FIELD_DISTANCE:
                return statute ? Rez.Strings.FldDistanceMi : Rez.Strings.FldDistanceKm;
            case Config.FIELD_NOTIFICATIONS:
                return Rez.Strings.FldNotifications;
            default:
                return Rez.Strings.FldSteps;
        }
    }

    // Fixed grid relative to the hour tens cell: [H][H][:][M][M] gap [s][s]. The group and the lines are
    // centered on the union ink of all digits, so the result depends only on the seconds setting. The space of the
    // seconds stays reserved in low-power mode, so hiding them never moves the time.
    hidden function layoutTime() as Void {
        var relMinX = 2 * FontData.TIME_CELL + FontData.TIME_COLON_ADV;
        var relSecX = relMinX + 2 * FontData.TIME_CELL + SEC_GAP;
        var left = FontData.TIME_INK_LEFT;
        var right;
        if (mShowSeconds) {
            right = relSecX + FontData.SMALL_CELL + FontData.SMALL_INK_RIGHT;
        } else {
            right = relMinX + FontData.TIME_CELL + FontData.TIME_INK_RIGHT;
        }
        mLineW = right - left;
        mLineX = mCx - mLineW / 2;
        mTimeX = mLineX - left;
        mMinX = mTimeX + relMinX;
        mSecX = mTimeX + relSecX;
    }

    // Day number left; weekday and month share a left edge.
    hidden function layoutDate(dc) as Void {
        var insetL = (mDay == 1 || (mDay >= 10 && mDay <= 19)) ? FontData.DAY_ONE_INK_INSET : FontData.DAY_INK_INSET;
        var insetR = mDay % 10 == 1 ? FontData.DAY_ONE_INK_INSET : FontData.DAY_INK_INSET;
        var dayW = mDayStr.length() * FontData.DAY_CELL - insetL - insetR;
        var wdW = dc.getTextWidthInPixels(mWeekdayStr, mLabelFont);
        var moW = dc.getTextWidthInPixels(mMonthStr, mLabelFont);
        var labelW = wdW > moW ? wdW : moW;
        var start = mCx - (dayW + DATE_GAP + labelW) / 2;
        mDayX = start - insetL;
        mLabelsX = start + dayW + DATE_GAP;
    }

    // Draws the complete face, grouped by color. The battery ring consists of two complementary arcs, so no part of
    // it is drawn twice: the remaining capacity (primary) runs counter-clockwise from 12 o'clock to mRingEnd and the
    // track covers the rest. Equal start and end angles draw a full circle (documented), used for 0 % and 100 %.
    hidden function draw(dc, sec) as Void {
        dc.setColor(mTrack, mBackground);
        dc.clear();
        dc.fillRectangle(mLineX, mTopLineY, mLineW, 1);
        dc.fillRectangle(mLineX, mBottomLineY, mLineW, 1);
        if (mShowRing) {
            dc.setPenWidth(RING_WIDTH);
            if (mBatteryPct < 100) {
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, mRingEnd, 90);
            }
        }

        // Text is drawn with a transparent background so overlapping line boxes never erase neighbors.
        dc.setColor(mPrimary, Graphics.COLOR_TRANSPARENT);
        if (mShowRing && mBatteryPct > 0) {
            dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 90, mRingEnd);
        }
        dc.drawText(mLabelsX, mMonthY, mLabelFont, mMonthStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(mTimeX, mTimeY, mTimeFont, mHourStr, Graphics.TEXT_JUSTIFY_LEFT);

        var hasField = mField != Config.FIELD_NONE;
        dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mDayX, mDayY, mDayFont, mDayStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(mMinX, mTimeY, mTimeFont, mMinStr, Graphics.TEXT_JUSTIFY_LEFT);
        if (hasField) {
            dc.drawText(mValueX, mValueY, mSmallFont, mFieldValue, Graphics.TEXT_JUSTIFY_LEFT);
        }

        dc.setColor(mTertiary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mLabelsX, mWeekdayY, mLabelFont, mWeekdayStr, Graphics.TEXT_JUSTIFY_LEFT);
        if (hasField) {
            dc.drawText(mLabelX, mLabelY, mLabelFont, mFieldLabel, Graphics.TEXT_JUSTIFY_LEFT);
        }
        if (mActive && mShowSeconds) {
            // Both digits separately from the tabular cell grid (no string allocation per second).
            dc.drawText(mSecX, mSecY, mSmallFont, mDigits[sec / 10], Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(mSecX + FontData.SMALL_CELL, mSecY, mSmallFont, mDigits[sec % 10], Graphics.TEXT_JUSTIFY_LEFT);
        }
    }
}
