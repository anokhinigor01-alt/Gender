import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// G1000-inspired primary flight display for a 454x454 round AMOLED.
class PfdView extends WatchUi.WatchFace {
    private const C = 227;              // screen centre
    private const R_IN = 186;           // inner edge of the compass rose
    private const ATT_TOP = 92;         // attitude window
    private const ATT_BOTTOM = 218;
    private const REF_Y = 155;          // aircraft symbol and tape pointers
    private const PITCH_PX = 1.1;       // pixels per Body Battery unit
    private const TAPE_H = 104;         // tape height from ATT_TOP
    private const TAPE_W = 58;
    private const HR_X = 82;
    private const ALT_X = 314;

    private const SKY = 0x1F6FD6;
    private const GROUND = 0x7A4A1E;
    private const SKY_DARK = 0x0F3669;
    private const GROUND_DARK = 0x3C240F;
    private const CYAN = 0x00E5FF;
    private const MAGENTA = 0xFF30FF;
    private const GREEN = 0x00E000;
    private const YELLOW = 0xFFE000;
    private const RED = 0xFF2020;
    private const GRAY = 0xA0A0A0;

    private const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    private const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
                            "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
    private const ROSE = ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"];

    private var _data as PfdData = new PfdData();
    private var _horizon as Number = REF_Y;
    private var _sleeping as Boolean = false;
    private var _time as FontType = Graphics.FONT_NUMBER_HOT;
    private var _timeAod as FontType = Graphics.FONT_NUMBER_HOT;
    private var _value as FontType = Graphics.FONT_XTINY;
    private var _label as FontType = Graphics.FONT_XTINY;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _time = WatchUi.loadResource(Rez.Fonts.Time) as FontResource;
        _timeAod = WatchUi.loadResource(Rez.Fonts.TimeAod) as FontResource;
        _value = WatchUi.loadResource(Rez.Fonts.Value) as FontResource;
        _label = WatchUi.loadResource(Rez.Fonts.Label) as FontResource;
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.clearClip();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);

        var clock = System.getClockTime();
        if (_sleeping) {
            drawAlwaysOn(dc, clock);
            return;
        }
        _data.update(clock.min);
        drawAttitude(dc);
        drawHrTape(dc);
        drawAltTape(dc);
        drawRose(dc, clock.sec);
        text(dc, C, 58, _value, Graphics.COLOR_WHITE, dateString(), Graphics.TEXT_JUSTIFY_CENTER);
        text(dc, C, 80, _label, CYAN, windString(), Graphics.TEXT_JUSTIFY_CENTER);
        text(dc, C, 270, _time, Graphics.COLOR_WHITE, timeString(clock), Graphics.TEXT_JUSTIFY_CENTER);
        drawFields(dc);
    }

    // Which Garmin screen belongs to the value drawn at this point.
    function targetAt(x as Number, y as Number) as Complications.Type? {
        if (y < 70) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
        }
        if (y < ATT_TOP) {
            return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
        }
        if (y < ATT_BOTTOM) {
            if (x < HR_X + TAPE_W) {
                return Complications.COMPLICATION_TYPE_HEART_RATE;
            }
            if (x < ALT_X) {
                return Complications.COMPLICATION_TYPE_BODY_BATTERY;
            }
            return y < 185 ? Complications.COMPLICATION_TYPE_ALTITUDE
                           : Complications.COMPLICATION_TYPE_SEA_LEVEL_PRESSURE;
        }
        if (y < 318) {
            return null;    // time
        }
        if (y < 351) {
            return x < C ? Complications.COMPLICATION_TYPE_CURRENT_WEATHER : null;
        }
        if (y < 380) {
            return x < C ? Complications.COMPLICATION_TYPE_STEPS
                         : Complications.COMPLICATION_TYPE_BATTERY;
        }
        if (_data.messages > 0 && x < 203) {
            return Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT;
        }
        return _data.sunLabel.equals("SR") ? Complications.COMPLICATION_TYPE_SUNRISE
                                           : Complications.COMPLICATION_TYPE_SUNSET;
    }

    // Always-on: dim thin digits, moved every minute against burn-in.
    private function drawAlwaysOn(dc as Dc, clock as System.ClockTime) as Void {
        var dx = ((clock.min % 5) - 2) * 14;
        var dy = (((clock.min * 2) % 5) - 2) * 14;
        text(dc, C + dx, C + dy, _timeAod, GRAY, timeString(clock), Graphics.TEXT_JUSTIFY_CENTER);
        text(dc, C + dx, C + dy + 76, _value, 0x707070, dateString(), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Pitch = Body Battery: the horizon is 50, the aircraft symbol points at the value.
    private function drawAttitude(dc as Dc) as Void {
        var bb = _data.bodyBattery;
        var pitch = bb == null ? 50 : bb;
        var horizon = (REF_Y + (pitch - 50) * PITCH_PX).toNumber();
        _horizon = horizon;
        var h = ATT_BOTTOM - ATT_TOP;

        dc.setClip(0, ATT_TOP, 2 * C, h);
        dc.setColor(GROUND, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, R_IN);
        if (horizon > ATT_TOP) {
            dc.setClip(0, ATT_TOP, 2 * C, horizon - ATT_TOP);
            dc.setColor(SKY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(C, C, R_IN);
        }
        dc.setClip(0, ATT_TOP, 2 * C, h);
        dc.setPenWidth(2);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(C - R_IN + 6, horizon, C + R_IN - 6, horizon);
        for (var v = 0; v <= 100; v += 10) {
            var y = (REF_Y - (v - pitch) * PITCH_PX).toNumber();
            if (v == 50 || y < ATT_TOP + 8 || y > ATT_BOTTOM - 8) {
                continue;
            }
            var major = v % 20 == 0;
            var half = major ? 26 : 12;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(C - half, y, C + half, y);
            if (major) {
                text(dc, C - half - 5, y, _label, Graphics.COLOR_WHITE, v.toString(), Graphics.TEXT_JUSTIFY_RIGHT);
                text(dc, C + half + 5, y, _label, Graphics.COLOR_WHITE, v.toString(), Graphics.TEXT_JUSTIFY_LEFT);
            }
        }

        // Aircraft symbol
        dc.setColor(YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[C, REF_Y], [C - 30, REF_Y + 24], [C - 14, REF_Y + 24]]);
        dc.fillPolygon([[C, REF_Y], [C + 30, REF_Y + 24], [C + 14, REF_Y + 24]]);
        dc.fillRectangle(C - 76, REF_Y - 2, 18, 5);
        dc.fillRectangle(C + 58, REF_Y - 2, 18, 5);
        dc.clearClip();
    }

    private function tapeBackground(dc as Dc, x as Number) as Void {
        // Darkened sky and ground in solid colours: setFill() with alpha would
        // override every later setColor() fill.
        dc.setClip(x, ATT_TOP, TAPE_W, TAPE_H);
        dc.setColor(GROUND_DARK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, R_IN);
        if (_horizon > ATT_TOP) {
            var skyH = _horizon - ATT_TOP;
            dc.setClip(x, ATT_TOP, TAPE_W, skyH < TAPE_H ? skyH : TAPE_H);
            dc.setColor(SKY_DARK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(C, C, R_IN);
        }
        dc.clearClip();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x, ATT_TOP + TAPE_H, TAPE_W, ATT_BOTTOM - ATT_TOP - TAPE_H);
    }

    private function drawHrTape(dc as Dc) as Void {
        tapeBackground(dc, HR_X);
        var edge = HR_X + TAPE_W;
        var hr = _data.hr;
        if (hr != null) {
            var ppu = 2.6;
            dc.setClip(HR_X, ATT_TOP, TAPE_W, TAPE_H);
            var z = _data.zones;
            if (z != null && z.size() >= 6) {
                band(dc, edge - 6, hr, ppu, z[0], z[3], GREEN);
                band(dc, edge - 6, hr, ppu, z[3], z[4], YELLOW);
                band(dc, edge - 6, hr, ppu, z[4], 260, RED);
            }
            for (var v = (hr / 10 - 3) * 10; v <= hr + 30; v += 10) {
                if (v < 0) {
                    continue;
                }
                var y = (REF_Y - (v - hr) * ppu).toNumber();
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(edge - 14, y - 1, 14, 2);
                text(dc, edge - 18, y, _label, Graphics.COLOR_WHITE, v.toString(), Graphics.TEXT_JUSTIFY_RIGHT);
            }
            dc.clearClip();
        }
        // Readout, pointing at the attitude window
        readout(dc, [[HR_X - 4, REF_Y - 15], [edge - 10, REF_Y - 15], [edge, REF_Y],
                     [edge - 10, REF_Y + 15], [HR_X - 4, REF_Y + 15]]);
        text(dc, edge - 12, REF_Y, _value, Graphics.COLOR_WHITE,
             hr == null ? "---" : hr.toString(), Graphics.TEXT_JUSTIFY_RIGHT);
        text(dc, HR_X + TAPE_W / 2, 207, _label, CYAN, "BPM", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawAltTape(dc as Dc) as Void {
        tapeBackground(dc, ALT_X);
        var alt = _data.altitude;
        if (alt != null) {
            var ppu = 0.52;
            dc.setClip(ALT_X, ATT_TOP, TAPE_W, TAPE_H);
            for (var v = (alt / 50 - 3) * 50; v <= alt + 150; v += 50) {
                var y = (REF_Y - (v - alt) * ppu).toNumber();
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(ALT_X, y - 1, 10, 2);
                text(dc, ALT_X + 14, y, _label, Graphics.COLOR_WHITE, v.toString(), Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.clearClip();
        }
        var right = ALT_X + TAPE_W + 8;
        readout(dc, [[ALT_X, REF_Y], [ALT_X + 10, REF_Y - 15], [right, REF_Y - 15],
                     [right, REF_Y + 15], [ALT_X + 10, REF_Y + 15]]);
        text(dc, right - 4, REF_Y, _value, Graphics.COLOR_WHITE,
             alt == null ? "----" : alt.toString(), Graphics.TEXT_JUSTIFY_RIGHT);
        var p = _data.pressure;
        text(dc, ALT_X + TAPE_W / 2, 207, _label, CYAN,
             p == null ? "----" : p.toString(), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Coloured range on the tape edge, like the airspeed arcs.
    private function band(dc as Dc, x as Number, value as Number, ppu as Float,
                          from as Number, to as Number, color as Number) as Void {
        var top = (REF_Y - (to - value) * ppu).toNumber();
        var bottom = (REF_Y - (from - value) * ppu).toNumber();
        if (top < ATT_TOP) { top = ATT_TOP; }
        if (bottom > ATT_TOP + TAPE_H) { bottom = ATT_TOP + TAPE_H; }
        if (bottom > top) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, top, 6, bottom - top);
        }
    }

    private function readout(dc as Dc, pts as Array<Graphics.Point2D>) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        dc.setPenWidth(2);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < pts.size(); i++) {
            var a = pts[i];
            var b = pts[(i + 1) % pts.size()];
            dc.drawLine(a[0], a[1], b[0], b[1]);
        }
    }

    // Fixed north-up card: watch faces get no live compass. The magenta marker counts seconds,
    // the cyan bug shows where the wind blows from.
    private function drawRose(dc as Dc, sec as Number) as Void {
        dc.setPenWidth(2);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var deg = 0; deg < 360; deg += 5) {
            var len = deg % 30 == 0 ? 9 : (deg % 10 == 0 ? 12 : 7);
            var a = Math.toRadians(deg);
            var s = Math.sin(a);
            var c = Math.cos(a);
            dc.drawLine(C + 225 * s, C - 225 * c, C + (225 - len) * s, C - (225 - len) * c);
        }
        for (var i = 0; i < 12; i++) {
            var a = Math.toRadians(i * 30);
            text(dc, C + 201 * Math.sin(a), C - 201 * Math.cos(a), _value,
                 Graphics.COLOR_WHITE, ROSE[i], Graphics.TEXT_JUSTIFY_CENTER);
        }
        var wind = _data.windBearing;
        if (wind != null) {
            marker(dc, wind, CYAN, 9);
        }
        marker(dc, sec * 6, MAGENTA, 7);
    }

    private function marker(dc as Dc, deg as Number, color as Number, half as Number) as Void {
        var a = Math.toRadians(deg);
        var s = Math.sin(a);
        var c = Math.cos(a);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [C + 209 * s, C - 209 * c],
            [C + 226 * s - half * c, C - 226 * c - half * s],
            [C + 226 * s + half * c, C - 226 * c + half * s]
        ]);
    }

    private function drawFields(dc as Dc) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x606060, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(C - 150, 322, C + 150, 322);
        dc.drawLine(C - 135, 351, C + 135, 351);
        dc.drawLine(C, 322, C, 380);
        dc.drawLine(C - 105, 380, C + 105, 380);

        var utc = Gregorian.utcInfo(Time.now(), Time.FORMAT_SHORT);
        var temp = _data.temp;
        var steps = _data.steps;
        field(dc, 82, 217, 337, "OAT", temp == null ? "--°" : temp.toString() + "°", Graphics.COLOR_WHITE);
        field(dc, 237, 372, 337, "UTC", utc.hour.format("%02d") + ":" + utc.min.format("%02d"), Graphics.COLOR_WHITE);
        field(dc, 104, 217, 366, "STP", steps == null ? "--" : steps.toString(), GREEN);
        var bat = _data.battery;
        field(dc, 237, 350, 366, "BAT", bat.toString() + "%",
              bat <= 10 ? RED : (bat <= 25 ? YELLOW : GREEN));
        if (_data.messages > 0) {
            // Annunciation replaces the sun line's left half
            text(dc, 162, 394, _label, YELLOW, "MSG", Graphics.TEXT_JUSTIFY_LEFT);
            field(dc, 208, 300, 394, _data.sunLabel, _data.sunTime, MAGENTA);
        } else {
            field(dc, 178, 276, 394, _data.sunLabel, _data.sunTime, MAGENTA);
        }
    }

    private function field(dc as Dc, left as Number, right as Number, y as Number,
                           label as String, value as String, color as Number) as Void {
        text(dc, left, y, _label, GRAY, label, Graphics.TEXT_JUSTIFY_LEFT);
        text(dc, right, y, _value, color, value, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function text(dc as Dc, x as Numeric, y as Numeric, font as FontType,
                          color as Number, str as String, justify as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, str, justify | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function timeString(clock as System.ClockTime) as String {
        var h = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12 == 0 ? 12 : h % 12;
        }
        return h.format("%02d") + ":" + clock.min.format("%02d");
    }

    private function windString() as String {
        var b = _data.windBearing;
        var s = _data.windSpeed;
        return "WIND " + (b == null ? "---" : b.format("%03d")) + "°/" + (s == null ? "--" : s.toString());
    }

    private function dateString() as String {
        var d = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return DAYS[(d.day_of_week as Number) - 1] + " " + d.day.format("%02d") + " "
             + MONTHS[(d.month as Number) - 1];
    }
}
