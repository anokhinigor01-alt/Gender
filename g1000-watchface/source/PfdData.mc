import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

// All values shown on the face. Any of them may be null: the view draws dashes.
class PfdData {
    var hr as Number?;
    var zones as Array<Number>?;
    var altitude as Number?;
    var pressure as Number?;
    var bodyBattery as Number?;
    var battery as Number = 0;
    var steps as Number?;
    var temp as Number?;
    var windBearing as Number?;
    var windSpeed as Number?;   // m/s
    var sunLabel as String = "SS";
    var sunTime as String = "--:--";
    var messages as Number = 0;

    private var _lastMinute as Number = -1;

    function initialize() {
        try {
            Complications.subscribeToUpdates(new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE));
            Complications.subscribeToUpdates(new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET));
        } catch (e) {
            System.println("subscribe: " + e.getErrorMessage());
        }
    }

    // Cheap values: every redraw. History, weather and sun: once a minute.
    function update(minute as Number) as Void {
        var settings = System.getDeviceSettings();
        messages = settings.notificationCount;

        var info = Activity.getActivityInfo();
        hr = null;
        altitude = null;
        pressure = null;
        if (info != null) {
            hr = info.currentHeartRate;
            var alt = info.altitude;
            if (alt != null) {
                if (settings.elevationUnits == System.UNIT_STATUTE) {
                    alt = alt * 3.28084;
                }
                altitude = Math.round(alt).toNumber();
            }
            var p = info.meanSeaLevelPressure;
            if (p != null) {
                pressure = Math.round(p / 100.0).toNumber();
            }
        }
        if (hr == null) {
            hr = lastHeartRate();
        }

        if (minute != _lastMinute) {
            _lastMinute = minute;
            updateSlow(settings);
        }
    }

    private function updateSlow(settings as System.DeviceSettings) as Void {
        battery = Math.round(System.getSystemStats().battery).toNumber();
        steps = ActivityMonitor.getInfo().steps;
        zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);

        bodyBattery = null;
        var it = SensorHistory.getBodyBatteryHistory({
            :period => 1,
            :order => SensorHistory.ORDER_NEWEST_FIRST
        });
        var sample = it.next();
        if (sample != null) {
            var bb = sample.data;
            if (bb != null) {
                bodyBattery = bb.toNumber();
            }
        }

        temp = null;
        windBearing = null;
        windSpeed = null;
        updateSun();
        var wx = Weather.getCurrentConditions();
        if (wx == null) {
            return;
        }
        var t = wx.temperature;
        if (t != null) {
            if (settings.temperatureUnits == System.UNIT_STATUTE) {
                t = t * 9.0 / 5.0 + 32;
            }
            temp = Math.round(t).toNumber();
        }
        windBearing = wx.windBearing;
        var ws = wx.windSpeed;
        if (ws != null) {
            windSpeed = Math.round(ws).toNumber();
        }
    }

    // Sunrise and sunset as the watch itself reports them, in seconds since local midnight.
    // The weather position is only a fallback: it is often missing.
    private function updateSun() as Void {
        var clock = System.getClockTime();
        var now = clock.hour * 3600 + clock.min * 60 + clock.sec;
        var rise = sunSeconds(Complications.COMPLICATION_TYPE_SUNRISE);
        var set = sunSeconds(Complications.COMPLICATION_TYPE_SUNSET);
        if (rise == null || set == null) {
            var wx = Weather.getCurrentConditions();
            var pos = wx == null ? null : wx.observationLocationPosition;
            if (pos != null) {
                rise = localSeconds(Weather.getSunrise(pos, Time.now()));
                set = localSeconds(Weather.getSunset(pos, Time.now()));
            }
        }
        var next = null;
        if (set != null && now < set && (rise == null || now >= rise)) {
            sunLabel = "SS";
            next = set;
        } else if (rise != null) {
            sunLabel = "SR";    // after sunset: today's time, about a minute off tomorrow's
            next = rise;
        }
        sunTime = next == null ? "--:--"
            : (next / 3600).format("%02d") + ":" + (next % 3600 / 60).format("%02d");
    }

    private function sunSeconds(type as Complications.Type) as Number? {
        try {
            var v = Complications.getComplication(new Complications.Id(type)).value;
            if (v instanceof Lang.Number) {
                return v;
            }
        } catch (e) {
            System.println("sun: " + e.getErrorMessage());
        }
        return null;
    }

    private function localSeconds(m as Time.Moment?) as Number? {
        if (m == null) {
            return null;
        }
        var g = Gregorian.info(m, Time.FORMAT_SHORT);
        return g.hour * 3600 + g.min * 60;
    }

    private function lastHeartRate() as Number? {
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null) {
            var v = sample.heartRate;
            if (v != null && v != ActivityMonitor.INVALID_HR_SAMPLE) {
                return v;
            }
        }
        return null;
    }
}
