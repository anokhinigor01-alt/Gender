import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class PfdApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new PfdView();
        return [view, new PfdDelegate(view)];
    }
}
