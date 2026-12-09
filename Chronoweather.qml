pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Item {
    id: clock

    required property BarBase bar
    readonly property Theme theme: bar.theme
    property bool takesFocus: true

    component Settings: QtObject {
        required property Theme theme
        property string locationId: "chronoweather"
        property string city: "London"
        property real latitude: 51.5074
        property real longitude: -0.1278
        property string units: "metric"
        property bool use24Hour: true
        property int forecastDays: 5
        property int updateInterval: 3600000
    }

    property Settings settings: Settings { theme: clock.theme }
    DataFolder { id: dataFolder }

    readonly property var _initPrefs: {
        try { return JSON.parse(FileStore.read(dataFolder.file("settings.json")) || "{}") }
        catch (e) { return ({}) }
    }
    property string userUnits: typeof _initPrefs.units === "string" ? _initPrefs.units : ""
    property int userClockMode: typeof _initPrefs.clockMode === "number" ? _initPrefs.clockMode : -1
    property var userPlace: (_initPrefs.place && typeof _initPrefs.place === "object") ? _initPrefs.place : null

    function savePrefs() {
        FileStore.write(dataFolder.file("settings.json"), JSON.stringify({
            units: userUnits,
            clockMode: userClockMode,
            place: userPlace
        }, null, 2))
    }

    readonly property string effectiveUnits: userUnits !== "" ? userUnits : settings.units
    readonly property bool isImperial: effectiveUnits.toLowerCase() === "imperial"
    readonly property string validUnits: isImperial ? "imperial" : "metric"
    readonly property string tempUnit: isImperial ? "°F" : "°C"
    readonly property bool use24Hour: userClockMode === -1 ? settings.use24Hour : (userClockMode === 1)
    readonly property real validLatitude: Math.max(-90, Math.min(90, settings.latitude))
    readonly property real validLongitude: Math.max(-180, Math.min(180, settings.longitude))
    readonly property int validForecastDays: Math.max(1, Math.min(14, settings.forecastDays))
    readonly property int validUpdateInterval: Math.max(60000, Math.min(86400000, settings.updateInterval))
    readonly property string validCity: settings.city.trim() !== "" ? settings.city.trim() : "London"

    property color textColor: "#cdd6f4"
    property color secondaryColor: "#a6adc8"
    property color tertiaryColor: "#6c7086"
    property color accentColor: "#89b4fa"
    property color textOnAccentColor: "#11111b"
    property color weatherColor: "#fab387"

    property font timeFont
    timeFont.family: theme.bar.font.family
    timeFont.pixelSize: 17
    timeFont.weight: 700

    property font dateFont
    dateFont.family: theme.bar.font.family
    dateFont.pixelSize: 11
    dateFont.weight: 600

    property font weatherFont
    weatherFont.family: theme.bar.font.family
    weatherFont.pixelSize: 17
    weatherFont.weight: 700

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
    readonly property var values: nativeForecast.values

    function glyph(condition: string): string {
        return glyphs[condition] ?? glyphs["default"]
    }

    function applySavedOrDefaultLocation() {
        if (userPlace) {
            nativeForecast.setLocation(userPlace)
        } else if (!nativeForecast.hasLocation) {
            nativeForecast.setLocation({
                name: validCity,
                latitude: validLatitude,
                longitude: validLongitude
            })
        }
    }

    function setUnits(newUnits: string) {
        userUnits = newUnits
        savePrefs()
        if (nativeForecast.hasLocation && nativeForecast.location) {
            nativeForecast.setLocation(nativeForecast.location)
        }
    }

    function setUse24Hour(val: bool) {
        userClockMode = val ? 1 : 0
        savePrefs()
    }

    property date now: new Date()

    function refresh() {
        now = new Date()
        tick.interval = 1000 - now.getMilliseconds()
        tick.restart()
    }

    WeatherForecast {
        id: nativeForecast
        locationId: clock.settings.locationId
        units: clock.validUnits
        forecastDays: clock.validForecastDays
        updateInterval: clock.validUpdateInterval

        Component.onCompleted: clock.applySavedOrDefaultLocation()
    }

    QtObject {
        id: forecastAdapter
        readonly property var values: {
            const v = nativeForecast.values ?? ({})
            const out = Object.assign({}, v)
            out.location = nativeForecast.hasLocation && nativeForecast.location?.name
                ? nativeForecast.location.name
                : clock.validCity
            return out
        }
        readonly property var days: nativeForecast.days ?? []
        readonly property var hours: nativeForecast.hours ?? []
        readonly property var upcoming: nativeForecast.upcoming ?? []
        readonly property var searchResults: nativeForecast.searchResults ?? []
        readonly property string savedPlaceText: nativeForecast.hasLocation && nativeForecast.location
            ? [nativeForecast.location.name, nativeForecast.location.region].filter(Boolean).join(", ")
            : clock.validCity
        property bool isFetching: false
        property var customDayData: null
        property var customDayHours: []

        function search(query: string) {
            nativeForecast.search(query)
        }
        function setLocation(place) { clock.userPlace = place; clock.savePrefs(); nativeForecast.setLocation(place) }
        function mapWmo(code: int): var {
            if (code === 0) return { cond: "sunnyDay", text: "Clear sky" }
            if (code === 1) return { cond: "sunnyDay", text: "Mainly clear" }
            if (code === 2) return { cond: "cloudyDay", text: "Partly cloudy" }
            if (code === 3) return { cond: "cloudyDay", text: "Overcast" }
            if (code === 45 || code === 48) return { cond: "foggyDay", text: "Fog" }
            if (code >= 51 && code <= 55) return { cond: "drizzleDay", text: "Drizzle" }
            if ((code >= 61 && code <= 65) || (code >= 80 && code <= 82)) return { cond: "rainyDay", text: "Rain" }
            if ((code >= 71 && code <= 77) || code === 85 || code === 86) return { cond: "snowyDay", text: "Snow" }
            if (code >= 95) return { cond: "thunderstormDay", text: "Thunderstorm" }
            return { cond: "cloudyDay", text: "Cloudy" }
        }

        function handleDateData(res, dateStr: string) {
            isFetching = false
            try {
                if (!res) return
                if (!res.daily || !res.daily.time || res.daily.time.length === 0) return

                const dWmo = mapWmo(res.daily.weather_code[0])
                const dt = new Date(dateStr + "T12:00:00")
                const dHours = []
                const windU = clock.isImperial ? " mph" : " km/h"
                let sumWind = 0, sumHum = 0, sumFeels = 0, cnt = 0

                for (let h = 0; h < 24; h++) {
                    if (res.hourly && res.hourly.time && h < res.hourly.time.length) {
                        const hWmo = mapWmo(res.hourly.weather_code[h])
                        const wVal = res.hourly.wind_speed_10m[h] ?? 0
                        const humVal = res.hourly.relative_humidity_2m[h] ?? 0
                        const fVal = res.hourly.apparent_temperature[h] ?? res.hourly.temperature_2m[h]
                        sumWind += wVal; sumHum += humVal; sumFeels += fVal; cnt++

                        dHours.push({
                            time: String(res.hourly.time[h]).split("T")[1],
                            temperature: res.hourly.temperature_2m[h],
                            feelslike: (Math.round(fVal * 10) / 10) + clock.tempUnit,
                            wind: (Math.round(wVal * 10) / 10) + windU,
                            humidity: Math.round(humVal) + "%",
                            condition: hWmo.cond,
                            text: hWmo.text,
                            rainChance: (res.hourly.precipitation_probability ? (res.hourly.precipitation_probability[h] ?? 0) : 0) + "%"
                        })
                    }
                }

                const n = Math.max(1, cnt)
                customDayData = {
                    weekday: dt.getDay(),
                    condition: dWmo.cond,
                    text: dWmo.text,
                    high: res.daily.temperature_2m_max[0],
                    low: res.daily.temperature_2m_min[0],
                    highText: Math.round(res.daily.temperature_2m_max[0]) + "°",
                    avgWind: (Math.round((sumWind / n) * 10) / 10) + windU,
                    avgHumid: Math.round(sumHum / n) + "%",
                    rainChance: (res.daily.precipitation_probability_max ? (res.daily.precipitation_probability_max[0] ?? 0) : 0) + "%",
                    avgFeels: (Math.round((sumFeels / n) * 10) / 10) + clock.tempUnit
                }
                customDayHours = dHours
            } catch (e) {}
        }

        function fetchForDate(dateStr: string, isPast: bool) {
            isFetching = true
            customDayData = null
            customDayHours = []

            const loc = (clock.userPlace && Number.isFinite(clock.userPlace.latitude))
                ? clock.userPlace
                : (nativeForecast.hasLocation && nativeForecast.location ? nativeForecast.location : { latitude: clock.validLatitude, longitude: clock.validLongitude })

            const baseHost = isPast
                ? ["https://archive-api", "open-meteo", "com/v1/archive"].join(".")
                : ["https://api", "open-meteo", "com/v1/forecast"].join(".")
            const unitQ = clock.isImperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : ""
            const url = baseHost
                + "?latitude=" + loc.latitude + "&longitude=" + loc.longitude
                + "&start_date=" + dateStr + "&end_date=" + dateStr
                + "&hourly=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,precipitation_probability"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max"
                + "&timezone=auto" + unitQ

            dateFetcher.pendingDate = dateStr
            if (dateFetcher.running) dateFetcher.kill()
            dateFetcher.command = ["curl.exe", "-s", "-L", "--max-time", "10", url]
            dateFetcher.run()
        }
    }

    property Component popout: Component {
        CalendarWeatherPopout {
            theme: clock.theme
            forecast: forecastAdapter
            now: clock.now
            use24Hour: clock.use24Hour
            iconFontFamily: clock.theme.bar.iconFont.family
            validUnits: clock.validUnits
            onChangeUnits: function(u) { clock.setUnits(u) }
            onChangeUse24Hour: function(v) { clock.setUse24Hour(v) }
        }
    }

    property real horizontalPadding: 8
    property real verticalPadding: 4
    implicitWidth: mainRow.implicitWidth + 2 * horizontalPadding
    implicitHeight: mainRow.implicitHeight + 2 * verticalPadding

    Component.onCompleted: refresh()

        Process {
        id: dateFetcher
        format: "json"
        property string pendingDate: ""
        onFinished: forecastAdapter.handleDateData(data, pendingDate)
        onFailed: forecastAdapter.isFetching = false
    }

    Timer {
        id: tick
        onTriggered: clock.refresh()
    }

    readonly property bool isVertical: Boolean(bar.vertical)

    GridLayout {
        id: mainRow
        anchors.centerIn: parent
        columns: clock.isVertical ? 1 : 2
        columnSpacing: 28
        rowSpacing: 8

        Column {
            Layout.alignment: clock.isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
            spacing: 1

            Text {
                anchors.horizontalCenter: clock.isVertical ? parent.horizontalCenter : undefined
                anchors.left: clock.isVertical ? undefined : parent.left
                text: clock.isVertical
                    ? Qt.formatTime(clock.now, clock.use24Hour ? "HH:mm" : "hh:mm")
                    : Qt.formatTime(clock.now, clock.use24Hour ? "HH:mm:ss" : "hh:mm:ss AP")
                color: clock.accentColor
                font.family: clock.timeFont.family
                font.pixelSize: clock.isVertical ? 15 : clock.timeFont.pixelSize
                font.weight: clock.timeFont.weight
            }

            Text {
                anchors.horizontalCenter: clock.isVertical ? parent.horizontalCenter : undefined
                anchors.left: clock.isVertical ? undefined : parent.left
                text: clock.isVertical
                    ? Qt.locale("en_US").toString(clock.now, "MMM dd")
                    : Qt.locale("en_US").toString(clock.now, "dddd, MMMM dd")
                color: clock.textColor
                font.family: clock.dateFont.family
                font.pixelSize: clock.dateFont.pixelSize
                font.weight: clock.dateFont.weight
            }
        }

        GridLayout {
            Layout.alignment: clock.isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
            columns: clock.isVertical ? 1 : 2
            columnSpacing: 8
            rowSpacing: 2
            visible: Boolean(clock.values && clock.values.temp !== undefined)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: clock.glyph(clock.values.condition ?? "")
                color: clock.weatherColor
                font.family: clock.theme.bar.iconFont.family
                font.pixelSize: clock.isVertical ? 18 : 20
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: clock.values.temp ?? ""
                color: clock.weatherColor
                font.family: clock.weatherFont.family
                font.pixelSize: clock.isVertical ? 13 : clock.weatherFont.pixelSize
                font.weight: clock.weatherFont.weight
            }
        }
    }
}









