# ChronoWeather

ChronoWeather is a YASB 3 widget addon featuring a live clock with seconds, date, and current weather on the bar. Clicking it opens an interactive dashboard with a monthly calendar, daylight sun arc, hourly forecast, 5-day outlook, historical/future date lookup, and built-in settings.

## Install

Install the addon from its GitHub repository:

```powershell
yasbc addons install https://github.com
```

Then add the addon ID to a bar in `config.yaml`:

```yaml
bars:
  yasb-bar:
    widgets:
      right:
        - ilyabaksonyan.chronoweather
```

## Features & Configuration

Click the widget on the bar to open the popup:

- **Calendar & Date Navigation:** Click any day in the calendar or use the `<` / `>` arrows to browse across weeks and months (fetches historical weather and extended forecasts up to 15 days ahead).
- **Built-in Settings (Gear Icon):**
  - **City:** Search by city name with keyboard navigation (`Up` / `Down` / `Enter`).
  - **Units:** Switch between `Metric (°C, km/h)` and `Imperial (°F, mph)`.
  - **Clock:** Switch between `24h` and `12h` formats.
- **Persistent Storage:** All preferences are saved in YASB's isolated `DataFolder` (`%LOCALAPPDATA%\YASB\data\ilyabaksonyan.chronoweather\`), surviving addon updates.

- **Network & External Tools:** Current weather and city search use YASB's built-in `WeatherForecast` service; browsing historical or extended dates sends the selected coordinates to the Open-Meteo API via `curl.exe`. No personal data is stored inside the addon folder.

