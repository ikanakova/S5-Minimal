using Toybox.WatchUi;

// Receives the power-budget notification for the partial (seconds) updates.
class FaceDelegate extends WatchUi.WatchFaceDelegate {
    hidden var mView;

    function initialize(view) {
        WatchFaceDelegate.initialize();
        mView = view;
    }

    function onPowerBudgetExceeded(powerInfo) as Void {
        mView.onPowerBudgetExceeded();
    }
}
