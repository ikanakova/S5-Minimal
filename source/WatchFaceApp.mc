using Toybox.Application;
using Toybox.WatchUi;

class WatchFaceApp extends Application.AppBase {
    hidden var mSettings;
    hidden var mView = null;

    function initialize() {
        AppBase.initialize();
        mSettings = new AppSettings();
    }

    function getInitialView() {
        if (mSettings.secondsMode == Config.SECONDS_ALWAYS) {
            mView = new AlwaysSecondsView(mSettings);
            return [mView, new FaceDelegate(mView)];
        }
        mView = new FaceView(mSettings);
        return [mView];
    }

    // Settings edited in the Connect IQ mobile app; the view applies the new revision on its next update.
    function onSettingsChanged() as Void {
        mSettings.load();
        WatchUi.requestUpdate();
    }

    function onStop(state) as Void {
        if (mView != null) {
            mView.releaseData();
        }
    }
}
