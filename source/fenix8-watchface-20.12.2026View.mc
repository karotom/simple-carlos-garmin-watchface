import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
using Toybox.Math;
import Toybox.System;
import Toybox.Time;
using Toybox.Time.Gregorian;
import Toybox.WatchUi;

class fenix8_watchface_20_12_2026View extends WatchUi.WatchFace {

    private var isAwake as Boolean = true;
    private var iconsFont as WatchUi.FontResource?;

    // Zmienne cache (oszczędzanie baterii)
    private var lastMinute as Number = -1;
    private var lastDay as Number = -1;
    private var cachedDateStr as String = "";
    private var cachedStepsStr as String = "0";
    private var cachedStepsTextWidth as Number = 0;
    private var stepsIconWidth as Number = 16;

    // Stałe wymiary ekranu (280x280 dla Fenix 8 51mm Solar)
    private var width as Number = 280;
    private var height as Number = 280;
    private var centerX as Number = 140;
    private var centerY as Number = 140;
    private var timeTotalWidth as Number = 0;
    private var hourWidth as Number = 0;
    private var sepWidth as Number = 0;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        width = dc.getWidth();
        height = dc.getHeight();
        centerX = width / 2;
        centerY = height / 2;

        iconsFont = WatchUi.loadResource(Rez.Fonts.IconsFont) as WatchUi.FontResource;
        if (iconsFont != null) {
            stepsIconWidth = dc.getTextWidthInPixels("s", iconsFont);
        }

        var timeFont = Graphics.FONT_NUMBER_THAI_HOT;
        hourWidth = dc.getTextWidthInPixels("00", timeFont);
        sepWidth = dc.getTextWidthInPixels(":", timeFont);
        timeTotalWidth = (hourWidth * 2) + sepWidth;
    }

    function onEnterSleep() as Void {
        isAwake = false;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        isAwake = true;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var clockTime = System.getClockTime();

        // 1. Odświeżaj kroki i datę tylko raz na minutę
        if (clockTime.min != lastMinute) {
            lastMinute = clockTime.min;

            var actInfo = ActivityMonitor.getInfo();
            var steps = (actInfo != null && actInfo.steps != null) ? actInfo.steps : 0;
            cachedStepsStr = steps.toString();
            // Mierzymy szerokość tekstu dla mniejszej czcionki FONT_TINY
            cachedStepsTextWidth = dc.getTextWidthInPixels(cachedStepsStr, Graphics.FONT_TINY);

            var now = Time.now();
            var dateInfo = Gregorian.info(now, Time.FORMAT_MEDIUM);
            if (dateInfo.day != lastDay) {
                lastDay = dateInfo.day;
                cachedDateStr = Lang.format("$1$ $2$", [dateInfo.day_of_week, dateInfo.day]);
            }
        }

        // 2. Czyszczenie ekranu
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // 3. Krótki pasek sekund (tylko po wybudzeniu)
        if (isAwake) {
            drawSecondsArc(dc, clockTime.sec);
        }

        // 4. Ikonki statusu bezpośrednio NAD godziną (zostawia wolną górę na stoper)
        drawStatusIcons(dc, 78);

        // 5. Duża pogrubiona godzina na środku
        var hourStr = clockTime.hour.format("%02d");
        var minStr = clockTime.min.format("%02d");
        var timeY = centerY - 2;
        var timeFont = Graphics.FONT_NUMBER_THAI_HOT;
        var startX = centerX - (timeTotalWidth / 2);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        drawBoldText(dc, startX, timeY, timeFont, hourStr);
        drawBoldText(dc, startX + hourWidth, timeY, timeFont, ":");

        dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
        drawBoldText(dc, startX + hourWidth + sepWidth, timeY, timeFont, minStr);

        // 6. Dolna linia danych na jednej wysokości (y = 192)
        var bottomRowY = 192;
        var sideMargin = 32; // Bezpieczny odstęp od okrągłej krawędzi ekranu
        var smallFont = Graphics.FONT_TINY;

        // A. Data po LEWEJ stronie (np. "Śro 30")
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            sideMargin,
            bottomRowY,
            smallFont,
            cachedDateStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // B. Kroki po PRAWEJ stronie (ikonka 's' + liczba wyrównana do prawego marginesu)
        var rightEdgeX = width - sideMargin;
        var gap = 5;

        // Najpierw rysujemy liczbę kroków wyrównaną do prawej krawędzi
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            rightEdgeX,
            bottomRowY,
            smallFont,
            cachedStepsStr,
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );

        // Następnie rysujemy ikonkę stóp 's' bezpośrednio na lewo od liczby kroków
        if (iconsFont != null) {
            var iconX = rightEdgeX - cachedStepsTextWidth - gap;
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                iconX,
                bottomRowY,
                iconsFont,
                "s",
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }

    // --- RYSOWANIE IKON STATUSU Z TWOJEJ CZCIONKI ---
    private function drawStatusIcons(dc as Dc, y as Number) as Void {
        if (iconsFont == null) {
            return;
        }

        var stats = System.getSystemStats();
        var settings = System.getDeviceSettings();
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        // A. Bluetooth ('p' = połączony, 'b' = niepołączony)
        var btX = centerX - 45;
        if (settings.phoneConnected) {
            dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
            dc.drawText(btX, y, iconsFont, "p", justify);
        } else {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(btX, y, iconsFont, "b", justify);
        }

        // B. Bateria ('c' = ładowanie, '0' = 91-100%, '1' = 1-10%, '2' = 11-20%, ..., '9' = 81-90%)
        var batX = centerX;
        var battery = stats.battery;
        var batChar = "0";
        var batColor = Graphics.COLOR_WHITE;

        if (stats.charging) {
            batChar = "c";
            batColor = Graphics.COLOR_GREEN;
        } else {
            var level = Math.ceil(battery / 10.0).toNumber();
            if (level >= 10) {
                batChar = "0";
            } else if (level <= 1) {
                batChar = "1";
                batColor = Graphics.COLOR_RED;
            } else if (level == 2) {
                batChar = "2";
                batColor = Graphics.COLOR_YELLOW;
            } else {
                batChar = level.toString();
            }
        }
        dc.setColor(batColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(batX, y, iconsFont, batChar, justify);

        // C. Nie przeszkadzać ('r' - tylko gdy aktywny, kolor jasnoszary jak data)
        if (settings.doNotDisturb) {
            var dndX = centerX + 45;
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(dndX, y, iconsFont, "r", justify);
        }
    }

    private function drawSecondsArc(dc as Dc, seconds as Number) as Void {
        var radius = centerX - 3;
        dc.setPenWidth(4);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        var segmentLength = 8;
        var centerAngle = (90 - (seconds * 6) + 360) % 360;
        var startAngle = (centerAngle + (segmentLength / 2)) % 360;
        var endAngle = (centerAngle - (segmentLength / 2) + 360) % 360;

        dc.drawArc(centerX, centerY, radius, Graphics.ARC_CLOCKWISE, startAngle, endAngle);
        dc.setPenWidth(1);
    }

    private function drawBoldText(dc as Dc, x as Number, y as Number, font as Graphics.FontType, text as String) as Void {
        var justify = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(x, y, font, text, justify);
        dc.drawText(x + 1, y, font, text, justify);
        dc.drawText(x, y + 1, font, text, justify);
        dc.drawText(x + 1, y + 1, font, text, justify);
    }
}
