using Toybox.Graphics;
import Toybox.Lang;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

// Minimal digital watch face: date, time with seconds, one data field and a battery ring.
//
// Drawing model: onUpdate() draws the complete face; onPartialUpdate() redraws only the two seconds
// digits inside a tight clip. Data are refreshed once per minute; layout only when its inputs change.
// The time uses a fixed digit grid like a classic digital watch: every digit has its own cell and the
// grid depends only on the seconds setting, so neither the time nor the divider lines ever move.
// Supported displays (280x280 and 260x260) share the same pixel density, so fonts and gaps keep the same
// pixel sizes everywhere; only the center and the ring radius follow the display size (see updateLayout).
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
    // Safety margin (px) around the seconds ink for anti-aliased edge pixels.
    const CLIP_PAD = 2;
    const RING_WIDTH = 4;
    const RING_MARGIN = 4;

    hidden var mSettings as AppSettings;
    hidden var mData;
    hidden var mSeenRevision = -1;

    hidden var mTimeFont = null;
    hidden var mDayFont = null;
    hidden var mSmallFont = null;
    hidden var mLabelFont = null;
    // Label fonts of the weekday/field label and of the month; see labelFontFor().
    hidden var mTertiaryLabelFont = null;
    hidden var mPrimaryLabelFont = null;
    hidden var mDigits as Array<String> = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"];

    // Colors and options copied from the settings in applySettings().
    hidden var mPrimary = 0x00FF00;
    hidden var mSecondary = 0xFFFFFF;
    hidden var mTertiary = 0x555555;
    hidden var mBackground = 0x000000;
    hidden var mTrack = 0x555555;
    hidden var mShowRing = true;
    hidden var mShowSecondsSetting = true;
    hidden var mField = Config.FIELD_STEPS;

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
    hidden var mSweep = 0.0;

    // Seconds state. Partial updates stay disabled after a power budget violation until the face restarts.
    hidden var mPartialSupported = false;
    hidden var mSleeping = false;
    hidden var mPowerExceeded = false;
    hidden var mSecVisible = false;

    // Dirty flags for the layout parts.
    hidden var mDirtyTime = true;
    hidden var mDirtyDate = true;
    hidden var mDirtyField = true;

    // Cached layout (absolute pixel positions).
    hidden var mWidth = 0;
    hidden var mHeight = 0;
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
    hidden var mClipX = 0;
    hidden var mClipY = 0;
    hidden var mClipW = 0;
    hidden var mClipH = 0;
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
        mPartialSupported = Toybox.WatchUi.WatchFace has :onPartialUpdate;
    }

    function onLayout(dc) as Void {
        loadFonts();
    }

    function onShow() as Void {
        mData.start();
        // Refresh minute data on the first update after returning to the face.
        mStamp = -1;
    }

    function onHide() as Void {
        mData.stop();
    }

    function onEnterSleep() as Void {
        mSleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        mSleeping = false;
        WatchUi.requestUpdate();
    }

    // Called from the delegate. The flag is never reset, so partial updates stay off until the face
    // restarts; the next permitted full update removes the last partially drawn seconds.
    function onPowerBudgetExceeded() as Void {
        mPowerExceeded = true;
        WatchUi.requestUpdate();
    }

    // Releases the Complications subscription (application stop).
    function releaseData() as Void {
        mData.stop();
    }

    function onUpdate(dc) as Void {
        if (mTimeFont == null) {
            loadFonts();
        }
        if (mSeenRevision != mSettings.revision) {
            applySettings();
        }

        var clock = System.getClockTime();
        var stamp = clock.hour * 60 + clock.min;
        if (stamp != mStamp) {
            mStamp = stamp;
            refreshMinute(clock);
        } else if (mData.takeChanged()) {
            refreshValue();
        }

        // Seconds are shown only while they stay current: high-power mode redraws every second, low-power
        // mode only through partial updates. The space stays reserved, so hiding them never moves the time.
        mSecVisible = mShowSecondsSetting && (!mSleeping || (mPartialSupported && !mPowerExceeded));

        updateLayout(dc);
        draw(dc, clock.sec);
    }

    function onPartialUpdate(dc) as Void {
        if (!mSecVisible || mPowerExceeded) {
            return;
        }
        var sec = System.getClockTime().sec;
        dc.setClip(mClipX, mClipY, mClipW, mClipH);
        dc.setColor(mBackground, mBackground);
        dc.fillRectangle(mClipX, mClipY, mClipW, mClipH);
        drawSeconds(dc, sec);
        dc.clearClip();
    }

    hidden function loadFonts() as Void {
        mTimeFont = WatchUi.loadResource(Rez.Fonts.TimeFont);
        mDayFont = WatchUi.loadResource(Rez.Fonts.DayFont);
        mSmallFont = WatchUi.loadResource(Rez.Fonts.SmallFont);
        mLabelFont = WatchUi.loadResource(Rez.Fonts.LabelFont);
    }

    hidden function applySettings() as Void {
        mSeenRevision = mSettings.revision;
        var p = mSettings.palette;
        mPrimary = p[Config.ROLE_PRIMARY];
        mSecondary = p[Config.ROLE_SECONDARY];
        mTertiary = p[Config.ROLE_TERTIARY];
        mBackground = p[Config.ROLE_BACKGROUND];
        mTrack = p[Config.ROLE_TRACK];
        mTertiaryLabelFont = labelFontFor(mTertiary);
        mPrimaryLabelFont = labelFontFor(mPrimary);
        mShowRing = mSettings.showRing;
        mShowSecondsSetting = mSettings.showSeconds;
        mField = mSettings.bottomField;
        mData.setField(mField);

        // Force a full data and layout refresh on the current frame.
        mStamp = -1;
        mDateKey = -1;
        mLabelKey = -1;
        mFieldValue = "";
        mDirtyTime = true;
        mDirtyDate = true;
        mDirtyField = true;
    }

    // The MIP frame buffer has four levels per color channel, so an anti-aliased edge needs at least one level
    // between the text and the background. Without it (e.g. dark gray on black) the partially covered pixels are
    // lost and the thin label strokes break up; such colors use the solid variant with identical metrics.
    hidden function labelFontFor(color as Number) {
        for (var shift = 0; shift <= 16; shift += 8) {
            var diff = ((color >> shift) & 0xFF) - ((mBackground >> shift) & 0xFF);
            if (diff > 0x55 || diff < -0x55) {
                return mLabelFont;
            }
        }
        return WatchUi.loadResource(Rez.Fonts.LabelSolidFont);
    }

    hidden function loadString(id) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Once-per-minute refresh of time strings, date, battery and the data field.
    hidden function refreshMinute(clock) as Void {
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
            mDirtyDate = true;
        }

        // The label depends only on the field and the distance unit; it is not reloaded every minute.
        var labelKey = mField * 2 + (mStatute ? 1 : 0);
        if (labelKey != mLabelKey) {
            mLabelKey = labelKey;
            mFieldLabel = mField == Config.FIELD_NONE ? "" : loadString(fieldLabelId(mField, mStatute));
            mDirtyField = true;
        }

        var battery = System.getSystemStats().battery;
        var pct = (battery + 0.5).toNumber();
        if (pct < 0) {
            pct = 0;
        } else if (pct > 100) {
            pct = 100;
        }
        mSweep = pct * 3.6;

        refreshValue();
        mData.takeChanged();
    }

    hidden function refreshValue() as Void {
        var value = "";
        if (mField != Config.FIELD_NONE) {
            value = mData.valueText(mField, mStatute, mDecSep, mThouSep);
        }
        if (!value.equals(mFieldValue)) {
            mFieldValue = value;
            mDirtyField = true;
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

    hidden function updateLayout(dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (w != mWidth || h != mHeight) {
            mWidth = w;
            mHeight = h;
            mCx = w / 2;
            mCy = h / 2;
            mRingRadius = (w < h ? w : h) / 2 - RING_MARGIN;
            // Equal gaps above and below the flat digit edges of the time.
            var flatTop = mCy - FontData.TIME_FLAT_H / 2;
            mTopLineY = flatTop - LINE_GAP - 1;
            mBottomLineY = flatTop + FontData.TIME_FLAT_H + LINE_GAP;
            mDirtyTime = true;
            mDirtyDate = true;
            mDirtyField = true;
        }
        if (mDirtyTime) {
            layoutTime();
            mDirtyTime = false;
        }
        if (mDirtyDate) {
            layoutDate(dc);
            mDirtyDate = false;
        }
        if (mDirtyField) {
            layoutField(dc);
            mDirtyField = false;
        }
    }

    // Fixed grid relative to the hour tens cell: [H][H][:][M][M] gap [s][s]. The group and the lines are
    // centered on the union ink of all digits, so the result depends only on the seconds setting.
    hidden function layoutTime() as Void {
        var relMinX = 2 * FontData.TIME_CELL + FontData.TIME_COLON_ADV;
        var relSecX = relMinX + 2 * FontData.TIME_CELL + SEC_GAP;
        var left = FontData.TIME_INK_LEFT;
        var right;
        if (mShowSecondsSetting) {
            right = relSecX + FontData.SMALL_CELL + FontData.SMALL_INK_RIGHT;
        } else {
            right = relMinX + FontData.TIME_CELL + FontData.TIME_INK_RIGHT;
        }
        var width = right - left;
        mLineW = width;
        mLineX = mCx - width / 2;
        mTimeX = mLineX - left;
        mMinX = mTimeX + relMinX;

        var flatTop = mCy - FontData.TIME_FLAT_H / 2;
        mTimeY = flatTop - FontData.TIME_FLAT_TOP;

        // Seconds share the flat top of the time; all seconds digits have the same vertical ink.
        mSecX = mTimeX + relSecX;
        mSecY = flatTop - FontData.SMALL_FLAT_TOP;
        mClipX = mSecX + FontData.SMALL_INK_LEFT - CLIP_PAD;
        mClipY = flatTop - CLIP_PAD;
        mClipW = FontData.SMALL_CELL + FontData.SMALL_INK_RIGHT - FontData.SMALL_INK_LEFT + 2 * CLIP_PAD;
        mClipH = FontData.SMALL_FLAT_H + 2 * CLIP_PAD;
    }

    // Day number left; weekday and month share a left edge. The weekday cap top sits on the digit top and
    // the month baseline on the digit baseline (fixed font metrics, independent of accents and descenders).
    hidden function layoutDate(dc) as Void {
        var insetL = (mDay == 1 || (mDay >= 10 && mDay <= 19)) ? FontData.DAY_ONE_INK_INSET : FontData.DAY_INK_INSET;
        var insetR = mDay % 10 == 1 ? FontData.DAY_ONE_INK_INSET : FontData.DAY_INK_INSET;
        var dayW = mDayStr.length() * FontData.DAY_CELL - insetL - insetR;
        var wdW = dc.getTextWidthInPixels(mWeekdayStr, mLabelFont);
        var moW = dc.getTextWidthInPixels(mMonthStr, mLabelFont);
        var labelW = wdW > moW ? wdW : moW;
        var start = mCx - (dayW + DATE_GAP + labelW) / 2;

        var dayBottom = mTopLineY - LINE_GAP;
        var dayTop = dayBottom - FontData.DAY_FLAT_H;

        mDayX = start - insetL;
        mDayY = dayTop - FontData.DAY_FLAT_TOP;
        mLabelsX = start + dayW + DATE_GAP;
        mWeekdayY = dayTop - FontData.LABEL_CAP_TOP;
        mMonthY = dayBottom - FontData.LABEL_BASE;
    }

    // Label and value are centered separately by their advance width. With the empty field both
    // strings are empty and nothing is drawn.
    hidden function layoutField(dc) as Void {
        mValueX = mCx - dc.getTextWidthInPixels(mFieldValue, mSmallFont) / 2;
        mLabelX = mCx - dc.getTextWidthInPixels(mFieldLabel, mLabelFont) / 2;
        var baseline = mBottomLineY + 1 + LABEL_TOP_GAP + FontData.LABEL_CAP_H;
        mLabelY = baseline - FontData.LABEL_BASE;
        mValueY = baseline + LABEL_VALUE_GAP - FontData.SMALL_FLAT_TOP;
    }

    hidden function draw(dc, sec) as Void {
        dc.setColor(Graphics.COLOR_TRANSPARENT, mBackground);
        dc.clear();

        if (mShowRing) {
            drawRing(dc);
        }

        dc.setColor(mTrack, mTrack);
        dc.fillRectangle(mLineX, mTopLineY, mLineW, 1);
        dc.fillRectangle(mLineX, mBottomLineY, mLineW, 1);

        // Text is drawn with a transparent background so overlapping line boxes never erase neighbors.
        dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mDayX, mDayY, mDayFont, mDayStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(mTertiary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mLabelsX, mWeekdayY, mTertiaryLabelFont, mWeekdayStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(mPrimary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mLabelsX, mMonthY, mPrimaryLabelFont, mMonthStr, Graphics.TEXT_JUSTIFY_LEFT);

        dc.drawText(mTimeX, mTimeY, mTimeFont, mHourStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mMinX, mTimeY, mTimeFont, mMinStr, Graphics.TEXT_JUSTIFY_LEFT);

        if (mSecVisible) {
            drawSeconds(dc, sec);
        }

        if (mField != Config.FIELD_NONE) {
            dc.setColor(mTertiary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(mLabelX, mLabelY, mTertiaryLabelFont, mFieldLabel, Graphics.TEXT_JUSTIFY_LEFT);
            dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(mValueX, mValueY, mSmallFont, mFieldValue, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // Draws both digits separately from the tabular cell grid (no string allocation per second).
    hidden function drawSeconds(dc, sec) as Void {
        dc.setColor(mTertiary, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mSecX, mSecY, mSmallFont, mDigits[sec / 10], Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(mSecX + FontData.SMALL_CELL, mSecY, mSmallFont, mDigits[sec % 10], Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Track (derived track color) plus remaining capacity (primary), starting at 12 o'clock and running
    // counter-clockwise. Every arc is split at 180 degrees so no call depends on how a full-circle sweep is
    // interpreted.
    hidden function drawRing(dc) as Void {
        dc.setPenWidth(RING_WIDTH);
        dc.setColor(mTrack, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
        dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 270, 90);

        if (mSweep > 0) {
            dc.setColor(mPrimary, Graphics.COLOR_TRANSPARENT);
            if (mSweep >= 360) {
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 270, 90);
            } else if (mSweep > 180) {
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 270, endAngle(mSweep));
            } else {
                dc.drawArc(mCx, mCy, mRingRadius, Graphics.ARC_COUNTER_CLOCKWISE, 90, endAngle(mSweep));
            }
        }
        dc.setPenWidth(1);
    }

    // End angle (degrees, 0 = 3 o'clock) of a counter-clockwise sweep that starts at 12 o'clock.
    hidden function endAngle(sweep) {
        var end = 90 + sweep;
        if (end >= 360) {
            end -= 360;
        }
        return end;
    }
}
