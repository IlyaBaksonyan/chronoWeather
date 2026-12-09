pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Themes

Item {
    id: root

    required property Theme theme
    required property var forecast
    required property date now
    required property bool use24Hour
    required property string iconFontFamily
        readonly property string tempUnit: validUnits === "imperial" ? "°F" : "°C"
    property string validUnits: "metric"
    property bool settingsOpen: false
    signal changeUnits(string newUnits)
    signal changeUse24Hour(bool newVal)

    property int monthOffset: 0
    property int targetMonthOffset: 0
    property int monthDir: 1

            property int selectedDayIndex: 0
    property int targetDayIndex: 0
    property int dayDir: 1
    property int selectedHourIndex: -1
        property date selectedDate: now
    property bool useCustomDate: false

    function formatIsoDate(d: date): string {
        const y = d.getFullYear()
        const m = d.getMonth() + 1
        const day = d.getDate()
        return y + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day
    }

    function isSameDate(d1: date, d2: date): bool {
        return d1.getFullYear() === d2.getFullYear()
            && d1.getMonth() === d2.getMonth()
            && d1.getDate() === d2.getDate()
    }

    function dayDiffFromToday(d: date): int {
        const t0 = new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate())
        const t1 = new Date(d.getFullYear(), d.getMonth(), d.getDate())
        return Math.round((t1.getTime() - t0.getTime()) / 86400000)
    }

        readonly property var activeHourSlot: (selectedHourIndex >= 0 && selectedHourIndex < hourlyList.length) ? hourlyList[selectedHourIndex] : null
    readonly property var activeDayObj: useCustomDate ? forecast.customDayData : ((selectedDayIndex > 0 && selectedDayIndex < daysList.length) ? daysList[selectedDayIndex] : null)
    readonly property var dayStats: {
        if (activeDayObj && activeDayObj.avgWind !== undefined) return activeDayObj
        const d = activeDayObj
        const hrs = (forecast.hours && !useCustomDate && selectedDayIndex < forecast.hours.length)
            ? (forecast.hours[selectedDayIndex] ?? [])
            : (hourlyList ?? [])
        const windU = root.validUnits === "imperial" ? " mph" : " km/h"

        let sumW = 0, cntW = 0, sumH = 0, cntH = 0, sumF = 0, cntF = 0, maxR = -1
        for (let i = 0; i < hrs.length; i++) {
            const h = hrs[i]
            if (Number.isFinite(h.windSpeed)) { sumW += h.windSpeed; cntW++ }
            if (Number.isFinite(h.humidity)) { sumH += h.humidity; cntH++ }
            if (Number.isFinite(h.feelsLike)) { sumF += h.feelsLike; cntF++ }
            else if (Number.isFinite(h.temperature)) { sumF += h.temperature; cntF++ }
            if (Number.isFinite(h.precipitationChance)) maxR = Math.max(maxR, h.precipitationChance)
        }

        const wVal = (d && Number.isFinite(d.windSpeed))
            ? ((Math.round(d.windSpeed * 10) / 10) + windU)
            : (cntW > 0 ? ((Math.round((sumW / cntW) * 10) / 10) + windU) : "--")
        const hVal = cntH > 0 ? (Math.round(sumH / cntH) + "%") : "--"
        const rVal = (d && Number.isFinite(d.precipitationChance))
            ? (Math.round(d.precipitationChance) + "%")
            : (maxR >= 0 ? (Math.round(maxR) + "%") : "--")
        const fVal = (d && Number.isFinite(d.feelsLikeHigh))
            ? ((Math.round(d.feelsLikeHigh * 10) / 10) + root.tempUnit)
            : (cntF > 0 ? ((Math.round((sumF / cntF) * 10) / 10) + root.tempUnit) : "--")

        return { avgWind: wVal, avgHumid: hVal, rainChance: rVal, avgFeels: fVal }
    }

    property real introProgress: 0.0
    property real dayFade: 1.0
    property real daySlide: 0.0
    property real calFade: 1.0
    property real calSlide: 0.0
    property real stripOffset: 0.0

    readonly property var v: forecast.values ?? ({})
    readonly property bool hasData: !forecast.isFetching && (useCustomDate ? Boolean(forecast.customDayData) : Boolean(v && v.temp !== undefined))
    readonly property var daysList: forecast.days ?? []
    readonly property var rawHours: useCustomDate
        ? (forecast.customDayHours ?? [])
        : (selectedDayIndex === 0 ? (forecast.upcoming ?? []) : (forecast.hours ? (forecast.hours[selectedDayIndex] ?? []) : []))
            readonly property var hourlyList: {
        const list = useCustomDate
            ? (forecast.customDayHours ?? [])
            : ((forecast.hours && forecast.hours[selectedDayIndex] && forecast.hours[selectedDayIndex].length > 0)
                ? forecast.hours[selectedDayIndex]
                : rawHours)
        if (!list || list.length === 0) return []
        if (list.length <= 8) return list

        const startIdx = list.length >= 24 ? 9 : 0
        const out = []
        for (let i = 0; i < 8; i++) {
            const idx = (startIdx + i * 3) % list.length
            if (list[idx]) out.push(list[idx])
        }
        return out
    }

    readonly property string weatherSummary: {
        if (!hourlyList || hourlyList.length === 0) return ""
        for (let i = 0; i < hourlyList.length; i++) {
            const h = hourlyList[i]
            const cond = String(h.condition ?? "").toLowerCase()
            const txt = String(h.text ?? h.condition_text ?? "").toLowerCase()
            const tStr = root.fmt24(h.time ?? h.hour ?? "")
            if (cond.includes("snow") || txt.includes("snow") || (h.snowChance ?? 0) >= 40) {
                return i === 0 ? "Snowing right now" : ("Snow expected around " + tStr)
            }
            if (cond.includes("rain") || cond.includes("drizzle") || txt.includes("rain") || (h.rainChance ?? 0) >= 40) {
                return i === 0 ? "Rain right now" : ("Rain expected around " + tStr)
            }
            if (cond.includes("thunder") || txt.includes("thunder")) {
                return "Thunderstorm around " + tStr
            }
        }
        const firstText = hourlyList[0]?.text ?? hourlyList[0]?.condition_text ?? root.v.condition_text ?? "--"
        return firstText ? (firstText + " through the day") : ""
    }

    readonly property real targetTempNum: {
        if (activeHourSlot && Number.isFinite(activeHourSlot.temperature)) {
            return activeHourSlot.temperature
        }
        if (useCustomDate && activeDayObj && Number.isFinite(activeDayObj.high)) return activeDayObj.high; if (!useCustomDate && targetDayIndex === 0) {
            const m = String(v.temp ?? "").match(/-?\d+(\.\d+)?/)
            return m ? parseFloat(m[0]) : 0
        }
        const d = daysList[targetDayIndex]
        if (Number.isFinite(d?.high)) return d.high
        const m = String(d?.highText ?? "").match(/-?\d+(\.\d+)?/)
        return m ? parseFloat(m[0]) : 0
    }
    property real animatedTempNum: targetTempNum
    Behavior on animatedTempNum { NumberAnimation { duration: 550; easing.type: Easing.OutQuart } }

    readonly property color cardBg: Qt.alpha(theme.colors.card, 0.92)
    readonly property color accentCream: "#f5e0dc"
    readonly property color textMain: theme.colors.text
    readonly property color textSub: theme.colors.textSecondary
    readonly property color textDim: theme.colors.textTertiary

    implicitWidth: 980; implicitHeight: 380
    width: 980; height: 380

    NumberAnimation {
        id: openAnim; target: root; property: "introProgress"
        from: 0.0; to: 1.0; duration: 500; easing.type: Easing.OutCubic
    }

    onVisibleChanged: { if (visible) { introProgress = 0.0; openAnim.restart() } }
    Component.onCompleted: { introProgress = 0.0; openAnim.restart() }

    SequentialAnimation {
        id: daySwitchAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "dayFade"; to: 0.0; duration: 150; easing.type: Easing.InSine }
            NumberAnimation { target: root; property: "daySlide"; to: -18 * root.dayDir; duration: 150; easing.type: Easing.InSine }
            NumberAnimation { target: root; property: "stripOffset"; to: -36 * root.dayDir; duration: 150; easing.type: Easing.InSine }
        }
        ScriptAction {
            script: {
                root.selectedDayIndex = root.targetDayIndex
                root.selectedHourIndex = -1
                root.daySlide = 18 * root.dayDir
                root.stripOffset = 36 * root.dayDir
            }
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "dayFade"; to: 1.0; duration: 300; easing.type: Easing.OutQuart }
            NumberAnimation { target: root; property: "daySlide"; to: 0.0; duration: 300; easing.type: Easing.OutQuart }
            NumberAnimation { target: root; property: "stripOffset"; to: 0.0; duration: 380; easing.type: Easing.OutCubic }
        }
    }

        function stepDate(delta: int) {
        const nextD = new Date(root.selectedDate.getFullYear(), root.selectedDate.getMonth(), root.selectedDate.getDate() + delta)
        const diff = root.dayDiffFromToday(nextD)
        const maxIdx = Math.min(4, Math.max(0, root.daysList.length - 1))

        if (diff >= 0 && diff <= maxIdx) {
            root.switchDay(diff)
            return
        }

        const mDiff = (nextD.getFullYear() - root.now.getFullYear()) * 12 + (nextD.getMonth() - root.now.getMonth())
        if (mDiff !== root.targetMonthOffset) {
            root.switchMonth(mDiff)
        }

        root.dayDir = delta >= 0 ? 1 : -1
        root.selectedDate = nextD
        root.selectedHourIndex = -1
        root.useCustomDate = true
        daySwitchAnim.restart()

        if (diff <= 15) {
            forecast.fetchForDate(root.formatIsoDate(nextD), diff < 0)
        } else {
            forecast.isFetching = false
            forecast.customDayData = null
            forecast.customDayHours = []
        }
    }

    function switchDay(newIdx: int) {
        const maxIdx = Math.min(4, Math.max(0, root.daysList.length - 1))
        if (newIdx < 0 || newIdx > maxIdx) return

        const targetD = new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() + newIdx)
        root.useCustomDate = false
        root.selectedDate = targetD

        const mDiff = (targetD.getFullYear() - root.now.getFullYear()) * 12 + (targetD.getMonth() - root.now.getMonth())
        if (mDiff !== root.targetMonthOffset) {
            root.switchMonth(mDiff)
        }

        if (newIdx === root.targetDayIndex) return
        if (daySwitchAnim.running) {
            daySwitchAnim.stop()
            root.selectedDayIndex = root.targetDayIndex
            root.dayFade = 1.0; root.daySlide = 0.0; root.stripOffset = 0.0
        }
        root.dayDir = newIdx > root.selectedDayIndex ? 1 : -1
        root.targetDayIndex = newIdx
        daySwitchAnim.restart()
    }

    SequentialAnimation {
        id: monthSwitchAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "calFade"; to: 0.0; duration: 150; easing.type: Easing.InSine }
            NumberAnimation { target: root; property: "calSlide"; to: -16 * root.monthDir; duration: 150; easing.type: Easing.InSine }
        }
        ScriptAction {
            script: {
                root.monthOffset = root.targetMonthOffset
                root.calSlide = 16 * root.monthDir
            }
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "calFade"; to: 1.0; duration: 280; easing.type: Easing.OutQuart }
            NumberAnimation { target: root; property: "calSlide"; to: 0.0; duration: 280; easing.type: Easing.OutQuart }
        }
    }

    function switchMonth(newOffset: int) {
        if (newOffset === root.targetMonthOffset) return
        if (monthSwitchAnim.running) {
            monthSwitchAnim.stop()
            root.monthOffset = root.targetMonthOffset
            root.calFade = 1.0; root.calSlide = 0.0
        }
        root.monthDir = newOffset > root.monthOffset ? 1 : -1
        root.targetMonthOffset = newOffset
        monthSwitchAnim.restart()
    }

                readonly property var glyphs: ({
        sunnyDay: "wb_sunny",
        clearNight: "bedtime",
        cloudyDay: "cloud",
        cloudyNight: "cloud",
        foggyDay: "foggy",
        foggyNight: "foggy",
        drizzleDay: "rainy",
        drizzleNight: "rainy",
        rainyDay: "rainy",
        rainyNight: "rainy",
        snowyDay: "ac_unit",
        snowyNight: "ac_unit",
        thunderstormDay: "thunderstorm",
        thunderstormNight: "thunderstorm",
        default: "cloud"
    })

        function condTimeSpan(dayIdx: int, targetCond): var {
        const hrs = (forecast.hours && forecast.hours[dayIdx]) ? forecast.hours[dayIdx] : []
        if (!hrs || hrs.length === 0) return { start: 0.0, end: 1.0 }

        const target = String(targetCond ?? "").toLowerCase()
        const group = target.includes("snow") ? "snow"
            : (target.includes("rain") || target.includes("drizzle")) ? "rain"
            : target.includes("thunder") ? "thunder"
            : target.includes("fog") ? "fog"
            : target.includes("cloud") ? "cloud"
            : "clear"

        let firstIdx = -1
        let lastIdx = -1
        for (let i = 0; i < hrs.length; i++) {
            const c = String(hrs[i]?.condition ?? "").toLowerCase()
            const match = (group === "snow" && c.includes("snow"))
                || (group === "rain" && (c.includes("rain") || c.includes("drizzle")))
                || (group === "thunder" && c.includes("thunder"))
                || (group === "fog" && c.includes("fog"))
                || (group === "cloud" && c.includes("cloud"))
                || (group === "clear" && (c.includes("sun") || c.includes("clear")))
            if (match) {
                if (firstIdx === -1) firstIdx = i
                lastIdx = i
            }
        }

        if (firstIdx === -1) return { start: 0.0, end: 1.0 }
        const total = Math.max(1, hrs.length)
        return {
            start: Math.max(0, firstIdx / total),
            end: Math.min(1, (lastIdx + 1) / total)
        }
    }
    function weatherGlyph(cond): string { return cond ? (glyphs[String(cond)] ?? glyphs["default"]) : glyphs["default"] }
    function shortWeekday(idx: int, wd): string {
        const names = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        if (typeof wd === "number" && wd >= 0 && wd <= 6) return names[wd]
        if (typeof wd === "string" && wd.length >= 3) return wd.slice(0, 3).toLowerCase()
        return names[new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() + idx).getDay()]
    }
    function fullWeekday(idx: int, wd): string {
        const names = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"]
        if (idx === 0) return names[root.now.getDay()]
        if (typeof wd === "number" && wd >= 0 && wd <= 6) return names[wd]
        if (typeof wd === "string" && wd.length > 0) return wd.toUpperCase()
        return names[new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() + idx).getDay()]
    }
    function parseMin(str): real {
        if (!str) return -1
        const m = String(str).match(/(\d{1,2}):(\d{2})/)
        if (!m) return -1
        let h = parseInt(m[1]); const min = parseInt(m[2])
        if (String(str).toLowerCase().includes("pm") && h < 12) h += 12
        if (String(str).toLowerCase().includes("am") && h === 12) h = 0
        return h * 60 + min
    }
    function fmt24(str): string {
        const mins = parseMin(str)
        if (mins < 0) return str || "09:22"
        const h = Math.floor(mins / 60); const m = mins % 60
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m
    }
    Rectangle {
        id: calCard
        x: 0; y: (1.0 - root.introProgress) * 14; opacity: root.introProgress
        width: 260; height: parent.height; radius: 18; color: root.cardBg; clip: true

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    width: 28; height: 28; radius: 8
                    color: prevHover.hovered ? Qt.alpha(root.textMain, 0.1) : "transparent"
                    Text { anchors.centerIn: parent; text: "<"; color: root.textSub; font.bold: true }
                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.switchMonth(root.targetMonthOffset - 1) }
                }
                Text {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; opacity: root.calFade
                    readonly property date shownDate: new Date(root.now.getFullYear(), root.now.getMonth() + root.monthOffset, 1)
                    text: Qt.locale("en_US").toString(shownDate, "MMMM yyyy").toUpperCase()
                    font.family: root.theme.popup.font.family; font.pixelSize: 13; font.bold: true; color: root.textMain
                }
                Rectangle {
                    width: 28; height: 28; radius: 8
                    color: nextHover.hovered ? Qt.alpha(root.textMain, 0.1) : "transparent"
                    Text { anchors.centerIn: parent; text: ">"; color: root.textSub; font.bold: true }
                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.switchMonth(root.targetMonthOffset + 1) }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                        text: modelData; font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textSub
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; rowSpacing: 4; columnSpacing: 4
                opacity: root.calFade; transform: Translate { x: root.calSlide }
                readonly property date viewDate: new Date(root.now.getFullYear(), root.now.getMonth() + root.monthOffset, 1)
                readonly property int firstWeekday: (viewDate.getDay() === 0 ? 6 : viewDate.getDay() - 1)
                readonly property int daysInMonth: new Date(viewDate.getFullYear(), viewDate.getMonth() + 1, 0).getDate()
                readonly property int daysInPrev: new Date(viewDate.getFullYear(), viewDate.getMonth(), 0).getDate()

                                Repeater {
                    model: 42
                    delegate: Rectangle {
                        required property int index
                        readonly property int dayOffset: index - parent.firstWeekday
                        readonly property date cellDate: new Date(parent.viewDate.getFullYear(), parent.viewDate.getMonth(), dayOffset + 1)
                        readonly property bool isCurrent: dayOffset >= 0 && dayOffset < parent.daysInMonth
                        readonly property int dayNum: cellDate.getDate()
                        readonly property bool isToday: root.isSameDate(cellDate, root.now)
                        readonly property bool isSelected: !isToday && root.isSameDate(cellDate, root.selectedDate)
                        readonly property int forecastDiff: root.dayDiffFromToday(cellDate)
                        readonly property bool hasForecast: forecastDiff >= 0 && forecastDiff < Math.min(5, root.daysList.length)

                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 8
                        color: isToday
                            ? root.accentCream
                            : (isSelected ? Qt.alpha(root.accentCream, 0.7) : (cellHover.hovered ? Qt.alpha(root.textMain, 0.1) : "transparent"))

                        Behavior on color { ColorAnimation { duration: 150 } }

                        HoverHandler {
                            id: cellHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            onTapped: {
                                if (forecastDiff >= 0 && forecastDiff < Math.min(5, root.daysList.length)) {
                                    root.switchDay(forecastDiff)
                                } else {
                                    root.dayDir = cellDate.getTime() >= root.selectedDate.getTime() ? 1 : -1
                                    root.selectedDate = cellDate
                                    root.selectedHourIndex = -1
                                    root.useCustomDate = true
                                    daySwitchAnim.restart()
                                    if (forecastDiff <= 15) {
                                        forecast.fetchForDate(root.formatIsoDate(cellDate), forecastDiff < 0)
                                    } else {
                                        forecast.isFetching = false
                                        forecast.customDayData = null
                                        forecast.customDayHours = []
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent; text: parent.dayNum
                            font.family: root.theme.popup.font.family; font.pixelSize: 12
                            font.bold: parent.isToday || parent.isSelected || parent.isCurrent
                            color: (parent.isToday || parent.isSelected)
                                ? "#11111b"
                                : (parent.isCurrent ? root.textMain : root.textDim)
                        }
                    }
                }
    }
        
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    width: 24; height: 24; radius: 7
                    color: root.settingsOpen ? root.accentCream : (gearHover.hovered ? Qt.alpha(root.textMain, 0.12) : "transparent")
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "settings"
                        font.family: root.iconFontFamily
                        font.pixelSize: 14
                        color: root.settingsOpen ? "#11111b" : root.textSub
                    }
                    HoverHandler { id: gearHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.settingsOpen = !root.settingsOpen }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.settingsOpen ? "Widget settings" : "Select a day to view its forecast"
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                    color: root.textDim
                }

                Item { width: 24; height: 24 }
            }
        }
    }

    Item {
        id: centerCol
        x: 276; y: 0; width: 432; height: parent.height; opacity: root.introProgress

        SunArc {
            x: 20; y: 8; width: parent.width - 40; height: 225; theme: root.theme; introFactor: root.introProgress
            opacity: (!root.useCustomDate && root.selectedDayIndex === 0) ? 1.0 : 0.35
            Behavior on opacity { NumberAnimation { duration: 300 } }
            sunriseMin: root.parseMin(root.v.sunrise) > 0 ? root.parseMin(root.v.sunrise) : 562
            sunsetMin: root.parseMin(root.v.sunset) > 0 ? root.parseMin(root.v.sunset) : 1010
            nowMin: root.now.getHours() * 60 + root.now.getMinutes()
            sunriseText: root.fmt24(root.v.sunrise || "--:--"); sunsetText: root.fmt24(root.v.sunset || "--:--")
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 106 - (1.0 - root.introProgress) * 10; spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root.now, root.use24Hour ? "HH:mm:ss" : "hh:mm:ss AP")
                font.family: root.theme.bar.font.family; font.pixelSize: 44; font.bold: true; color: "#cdd6f4"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.locale("en_US").toString(root.selectedDate, "dddd, MMMM dd")
                font.family: root.theme.popup.font.family; font.pixelSize: 13; font.bold: true; color: root.textSub
            }

            Rectangle {
                visible: root.weatherSummary !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: summaryLabel.implicitWidth + 18
                height: 22
                radius: 11
                color: Qt.alpha(root.cardBg, 0.85)
                opacity: root.dayFade

                Text {
                    id: summaryLabel
                    anchors.centerIn: parent
                    text: root.weatherSummary
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                    font.bold: true
                    color: "#f9e2af"
                }
            }
        }

        Item {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; height: 104; clip: true

            // Плейсхолдер из 8 карточек с "--" на время загрузки новой даты
            Row {
                visible: !root.hasData
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; spacing: 6
                Repeater {
                    model: ["09:00", "12:00", "15:00", "18:00", "21:00", "00:00", "03:00", "06:00"]
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        readonly property real dist: index - 3.5
                        width: 48; height: 92; radius: 12
                        color: Qt.alpha(root.cardBg, 0.7)
                        y: Math.abs(dist) * 1.6; rotation: dist * 1.4
                        Column {
                            anchors.centerIn: parent; spacing: 6
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData; font.family: root.theme.popup.font.family; font.pixelSize: 10; font.bold: true; color: root.textDim }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "--"; font.family: root.theme.popup.font.family; font.pixelSize: 13; font.bold: true; color: root.textDim }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "--°"; font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textDim }
                        }
                    }
                }
            }

            Row {
                visible: root.hasData
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; spacing: 6
                opacity: root.dayFade; transform: Translate { x: root.stripOffset }

                Repeater {
                    model: root.hourlyList
                    delegate: Rectangle {
                        required property var modelData; required property int index
                        readonly property bool isCurrentTime: !root.useCustomDate && root.selectedDayIndex === 0 && Math.abs(Math.floor(root.parseMin(modelData.time ?? modelData.hour ?? "") / 60) - root.now.getHours()) <= 1
                        readonly property bool isActive: root.selectedHourIndex >= 0 ? (index === root.selectedHourIndex) : isCurrentTime
                        readonly property real dist: index - 3.5
                        width: 48; height: 92; radius: 12
                        color: isActive ? root.accentCream : (hourHover.hovered ? Qt.alpha(root.textMain, 0.14) : Qt.alpha(root.cardBg, 0.7))
                        y: Math.abs(dist) * 1.6 - (isActive || hourHover.hovered ? 3 : 0); rotation: dist * 1.4
                        Behavior on color { ColorAnimation { duration: 220 } }
                        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        HoverHandler { id: hourHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                root.selectedHourIndex = (root.selectedHourIndex === index) ? -1 : index
                            }
                        }

                        Column {
                            anchors.centerIn: parent; spacing: 5
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.fmt24(modelData.time ?? modelData.hour ?? ""); font.family: root.theme.popup.font.family; font.pixelSize: 10; font.bold: true; color: isActive ? "#11111b" : root.textSub }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.weatherGlyph(modelData.condition); font.family: root.iconFontFamily; font.pixelSize: 17; color: isActive ? "#11111b" : root.textMain }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Number.isFinite(modelData.temperature) ? (Math.round(modelData.temperature * 10) / 10) + "°" : (modelData.temp ?? "--°"); font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: isActive ? "#11111b" : root.textMain }
                        }
                    }
                }
            }
        }
    }
        ColumnLayout {
        id: rightCol
        visible: !root.settingsOpen
        x: 724; y: (1.0 - root.introProgress) * 14; opacity: root.introProgress
        width: 256; height: parent.height; spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                width: 28; height: 28; radius: 8; color: prevDayHover.hovered ? Qt.alpha(root.textMain, 0.12) : root.cardBg
                Text { anchors.centerIn: parent; text: "<"; color: root.textSub; font.bold: true }
                HoverHandler { id: prevDayHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.stepDate(-1) }
            }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; opacity: root.dayFade; transform: Translate { x: root.daySlide }
                text: root.useCustomDate ? root.fullWeekday(-1, root.selectedDate.getDay()) : root.fullWeekday(root.selectedDayIndex, root.daysList[root.selectedDayIndex]?.weekday)
                font.family: root.theme.popup.font.family; font.pixelSize: 12; font.bold: true; color: root.textMain
            }
            Rectangle {
                width: 28; height: 28; radius: 8; color: nextDayHover.hovered ? Qt.alpha(root.textMain, 0.12) : root.cardBg
                Text { anchors.centerIn: parent; text: ">"; color: root.textSub; font.bold: true }
                HoverHandler { id: nextDayHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.stepDate(1) }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 0
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 32
                text: root.hasData ? ((Math.round(root.animatedTempNum * 10) / 10).toFixed(1) + root.tempUnit) : "--°C"
                font.family: root.theme.bar.font.family; font.pixelSize: 58; font.bold: true; color: "#cdd6f4"
            }
            Item {
                id: citySpoiler
                Layout.fillWidth: true
                implicitHeight: 20

                property bool revealed: false
                readonly property string realCity: root.v.location ?? "--"
                readonly property string maskedCity: realCity === "--" ? "--" : "••••••"

                // Таймер задержки перед расшифровкой (600 мс удержания курсора)
                Timer {
                    id: revealTimer
                    interval: 600
                    repeat: false
                    onTriggered: citySpoiler.revealed = true
                }

                // Таймер повторного скрытия после увода курсора (1500 мс)
                Timer {
                    id: hideTimer
                    interval: 1500
                    repeat: false
                    onTriggered: citySpoiler.revealed = false
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered) {
                            hideTimer.stop()
                            revealTimer.restart()
                        } else {
                            revealTimer.stop()
                            hideTimer.restart()
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: citySpoiler.revealed ? citySpoiler.realCity : citySpoiler.maskedCity
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 13
                    font.bold: true
                    color: citySpoiler.revealed ? root.textMain : root.textSub
                    opacity: citySpoiler.revealed ? 1.0 : 0.75
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                    Behavior on color { ColorAnimation { duration: 250 } }
                }
            }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; opacity: root.dayFade; transform: Translate { x: root.daySlide * 0.6 }
                text: !root.hasData ? "--" : (root.activeHourSlot ? (root.activeHourSlot.text + " at " + root.fmt24(root.activeHourSlot.time)) : (root.useCustomDate ? (root.activeDayObj?.text ?? "--") : (root.selectedDayIndex === 0 ? (root.v.condition_text ?? "--") : (root.daysList[root.selectedDayIndex]?.text ?? "--"))))
                font.family: root.theme.popup.font.family; font.pixelSize: 11; color: root.textSub
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Repeater {
                model: root.daysList.slice(0, 5)
                delegate: Rectangle {
                    required property var modelData; required property int index
                    readonly property bool isSel: !root.useCustomDate && index === root.targetDayIndex
                                        Layout.fillWidth: true; height: 76; radius: 10
                    color: isSel ? root.cardBg : (dayCardHover.hovered ? Qt.alpha(root.textMain, 0.08) : "transparent")
                    scale: isSel ? 1.03 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                    Column {
                        anchors.centerIn: parent; spacing: 4
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.shortWeekday(index, modelData.weekday); font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: isSel; color: isSel ? root.textMain : root.textSub }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.weatherGlyph(modelData.condition); font.family: root.iconFontFamily; font.pixelSize: 16; color: root.textMain }

                        Item {
                            id: barBox
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34; height: 4
                            readonly property var spanObj: root.condTimeSpan(index, modelData.condition)

                            Rectangle {
                                anchors.fill: parent; radius: 2
                                color: Qt.alpha(root.textMain, 0.14)

                                Rectangle {
                                    x: parent.width * barBox.spanObj.start
                                    width: Math.max(5, parent.width * (barBox.spanObj.end - barBox.spanObj.start))
                                    height: parent.height; radius: 2
                                    color: isSel ? root.accentCream : "#cdd6f4"
                                }
                            }
                        }

                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Number.isFinite(modelData.high) ? Math.round(modelData.high) + "°" : (modelData.highText ?? "--°"); font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textMain }
                    }
                    HoverHandler { id: dayCardHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.switchDay(index) }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
            Repeater {
                                model: [
                    { icon: "air", label: "Wind", val: !root.hasData ? "--" : (root.activeHourSlot ? (root.activeHourSlot.wind ?? (Number.isFinite(root.activeHourSlot.windSpeed) ? (Math.round(root.activeHourSlot.windSpeed * 10) / 10) + (root.validUnits === "imperial" ? " mph" : " km/h") : "--")) : (root.dayStats ? (root.dayStats.avgWind ?? "--") : (root.v.wind ?? "--"))) },
                    { icon: "water_drop", label: "Humid", val: !root.hasData ? "--" : (root.activeHourSlot ? (typeof root.activeHourSlot.humidity === "string" ? root.activeHourSlot.humidity : (Number.isFinite(root.activeHourSlot.humidity) ? Math.round(root.activeHourSlot.humidity) + "%" : "--")) : (root.dayStats ? (root.dayStats.avgHumid ?? "--") : (root.v.humidity ?? "--"))) },
                    { icon: "rainy", label: "Rain", val: !root.hasData ? "--" : (root.activeHourSlot ? (root.activeHourSlot.rainChanceStr ?? (Number.isFinite(root.activeHourSlot.precipitationChance) ? Math.round(root.activeHourSlot.precipitationChance) + "%" : (Number.isFinite(root.activeHourSlot.rainChance) ? root.activeHourSlot.rainChance + "%" : "--"))) : (root.dayStats ? (root.dayStats.rainChance ?? "--") : (root.v.precipitation_probability ?? "--"))) },
                    { icon: "thermostat", label: "Feels", val: !root.hasData ? "--" : (root.activeHourSlot ? (root.activeHourSlot.feelslike ?? (Number.isFinite(root.activeHourSlot.feelsLike) ? (Math.round(root.activeHourSlot.feelsLike * 10) / 10) + root.tempUnit : "--")) : (root.dayStats ? (root.dayStats.avgFeels ?? "--") : (root.v.feelslike ?? root.v.temp ?? "--"))) }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; height: 44; radius: 10; color: root.cardBg
                    Row {
                        anchors.centerIn: parent; spacing: 8
                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.icon; font.family: root.iconFontFamily; font.pixelSize: 15; color: root.textSub }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 0
                            Text { text: modelData.val; font.family: root.theme.popup.font.family; font.pixelSize: 12; font.bold: true; color: root.textMain }
                            Text { text: modelData.label; font.family: root.theme.popup.font.family; font.pixelSize: 10; color: root.textDim }
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: settingsCol
        visible: root.settingsOpen
        x: 724; y: 0
        width: 256; height: parent.height; spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "settings"
                font.family: root.theme.popup.font.family
                font.pixelSize: 12; font.bold: true; color: root.textMain
            }
            Rectangle {
                width: 54; height: 26; radius: 8
                color: doneHover.hovered ? Qt.alpha(root.accentCream, 0.85) : root.accentCream
                Text {
                    anchors.centerIn: parent; text: "Done"
                    font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: "#11111b"
                }
                HoverHandler { id: doneHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.settingsOpen = false }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 6
            Text {
                text: "City"
                font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textSub
            }
            TextField {
                id: cityField
                Layout.fillWidth: true; height: 34
                leftPadding: 12; rightPadding: 12
                property bool typing: false
                readonly property string saved: root.forecast.savedPlaceText ?? ""
                placeholderText: "Search a city, e.g. London"
                placeholderTextColor: root.textDim
                color: root.textMain
                font.family: root.theme.popup.font.family; font.pixelSize: 12
                background: Rectangle { radius: 10; color: root.cardBg }
                focus: true
                selectByMouse: true
                onPressed: {
                    forceActiveFocus()
                    if (!typing) {
                        typing = true
                        selectAll()
                    }
                }
                property int selectedIndex: 0
                function pickCity(item) {
                    if (!item) return
                    root.forecast.setLocation(item)
                    typing = false
                    selectedIndex = 0
                    text = root.forecast.savedPlaceText
                }
                Keys.onDownPressed: {
                    const cnt = (root.forecast.searchResults ?? []).length
                    if (cnt > 0) selectedIndex = (selectedIndex + 1) % cnt
                }
                Keys.onUpPressed: {
                    const cnt = (root.forecast.searchResults ?? []).length
                    if (cnt > 0) selectedIndex = (selectedIndex - 1 + cnt) % cnt
                }
                Keys.onReturnPressed: {
                    const list = root.forecast.searchResults ?? []
                    if (typing && list.length > 0) pickCity(list[Math.max(0, Math.min(selectedIndex, list.length - 1))])
                }
                Keys.onEnterPressed: Keys.onReturnPressed(event)
                Keys.onEscapePressed: { typing = false; text = saved }
                onTextEdited: {
                    typing = true
                    selectedIndex = 0
                    if (text.length >= 2) root.forecast.search(text)
                }
                onSavedChanged: { if (!typing) text = saved }
                onActiveFocusChanged: { if (!activeFocus) { typing = false; text = saved } }
                Component.onCompleted: text = saved
            }

            ListView {
                id: cityResultsList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 108)
                visible: cityField.typing && cityField.text.length >= 2 && count > 0
                clip: true; spacing: 2
                currentIndex: cityField.selectedIndex
                model: root.forecast.searchResults ?? []
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isKeySel: index === cityField.selectedIndex
                    width: ListView.view.width; height: 32; radius: 8
                    color: isKeySel ? root.accentCream : (resHover.hovered ? Qt.alpha(root.textMain, 0.12) : root.cardBg)
                    Text {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.name + (modelData.region ? " · " + modelData.region : "")
                        font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: isKeySel
                        color: isKeySel ? "#11111b" : root.textMain
                        elide: Text.ElideRight
                    }
                    HoverHandler {
                        id: resHover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered) cityField.selectedIndex = index
                    }
                    TapHandler { onTapped: cityField.pickCity(modelData) }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 6
            Text {
                text: "Units"
                font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textSub
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: [
                        { id: "metric", label: "Metric (°C)" },
                        { id: "imperial", label: "Imperial (°F)" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: root.validUnits === modelData.id
                        Layout.fillWidth: true; height: 32; radius: 10
                        color: active ? root.accentCream : (uHover.hovered ? Qt.alpha(root.textMain, 0.12) : root.cardBg)
                        Text {
                            anchors.centerIn: parent; text: modelData.label
                            font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true
                            color: active ? "#11111b" : root.textMain
                        }
                        HoverHandler { id: uHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { root.validUnits = modelData.id; root.changeUnits(modelData.id) } }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 6
            Text {
                text: "Clock"
                font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true; color: root.textSub
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: [
                        { val: true, label: "24h" },
                        { val: false, label: "12h" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: root.use24Hour === modelData.val
                        Layout.fillWidth: true; height: 32; radius: 10
                        color: active ? root.accentCream : (cHover.hovered ? Qt.alpha(root.textMain, 0.12) : root.cardBg)
                        Text {
                            anchors.centerIn: parent; text: modelData.label
                            font.family: root.theme.popup.font.family; font.pixelSize: 11; font.bold: true
                            color: active ? "#11111b" : root.textMain
                        }
                        HoverHandler { id: cHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { root.use24Hour = modelData.val; root.changeUse24Hour(modelData.val) } }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}









