// Watch face with seconds in low-power mode. The system calls onPartialUpdate() every second in low-power mode as soon
// as a view defines it, even if it returns immediately. Therefore only this view defines it, and the application uses
// this view only if the seconds mode is Always at startup (a watch face cannot replace its view while it runs).
class AlwaysSecondsView extends FaceView {
    function initialize(settings as AppSettings) {
        FaceView.initialize(settings);
        mPartialUpdates = Toybox.WatchUi.WatchFace has :onPartialUpdate;
    }

    function onPartialUpdate(dc) as Void {
        if (mLowPowerSeconds) {
            updateSeconds(dc);
        }
    }

    // Called from the delegate. The system stops partial updates until the face restarts, so from now on the seconds
    // are shown only in active mode; the requested full update removes the last partially drawn seconds.
    function onPowerBudgetExceeded() as Void {
        mPartialUpdates = false;
        applySecondsMode();
        Toybox.WatchUi.requestUpdate();
    }
}
