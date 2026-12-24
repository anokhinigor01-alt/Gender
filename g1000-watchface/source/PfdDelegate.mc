import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Touch and hold on a value opens the matching Garmin screen.
// A plain tap is not delivered to watch faces outside of the configuration mode.
class PfdDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as PfdView;

    function initialize(view as PfdView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        var type = _view.targetAt(xy[0], xy[1]);
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            System.println("exitTo failed: " + e.getErrorMessage());
        }
        return false;
    }
}
