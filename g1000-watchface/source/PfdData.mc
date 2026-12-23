import Toybox.Activity;
import Toybox.ActivityMonitor;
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
    var heading as Number?;     // degrees, 0..359
    var hr as Number?;
    var zones as Array<Number>?;
    var altitude as Number?;
    var pressure as Number?;
    var bodyBattery as Number?;
    var battery as Number = 0;
    var steps as Number?;
    var temp as Number?;
    var windBearing as Number?;
    var sunLabel as String = "SS";
    var sunTime as String = "--:--";
    var messages as Number = 0;

    private var _lastMinute as Number = -1;

    function initialize() {
    }

    // Cheap values: every redraw. History, weather and sun: once a minute.
    function update(minute as Number) as Void {
        var settings = System.getDeviceSettings();
        messages = settings.notificationCount;

        var info = Activity.getActivityInfo();
        heading = null;
        hr = null;
        altitude = null;
        pressure = null;
        if (info != null) {
            hr = info.currentHeartRate;
            // Watch faces have no access to Toybox.Sensor, this is the only heading source.
            var rad = info.currentHeading;
            if (rad != null) {
                heading = ((Math.round(Math.toDegrees(rad)).toNumber() % 360) + 360) % 360;
            }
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
        sunTime = "--:--";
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

        var pos = wx.observationLocationPosition;
        if (pos != null) {
            var now = Time.now();
            var rise = Weather.getSunrise(pos, now);
            var set = Weather.getSunset(pos, now);
            var next = null;
            if (rise != null && now.lessThan(rise)) {
                sunLabel = "SR";
                next = rise;
            } else if (set != null && now.lessThan(set)) {
                sunLabel = "SS";
                next = set;
            } else {
                sunLabel = "SR";
                next = Weather.getSunrise(pos, now.add(new Time.Duration(Gregorian.SECONDS_PER_DAY)));
            }
            if (next != null) {
                var g = Gregorian.info(next, Time.FORMAT_SHORT);
                sunTime = g.hour.format("%02d") + ":" + g.min.format("%02d");
            }
        }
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
