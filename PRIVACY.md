# Privacy

This document describes what the S5 Minimal watch face does with data. It is based on the application source code in this repository.

## Summary

- No advertisements and no monetization.
- No telemetry, analytics, crash reporting or tracking.
- No network communication by the application. It does not use the Connect IQ communication APIs, has no background service, and requests no network, positioning, sensor-history or user-profile permission.
- No accounts and no servers operated by the project.
- Settings are stored locally by the Connect IQ platform as application properties.

## Data read by the watch face

The watch face accesses a limited set of device information for its display features. Values are read on the watch, kept in memory while the watch face runs, and are not written to storage or transmitted by the application.

| Information | Connect IQ API | Purpose |
|---|---|---|
| Current time and date | `System.getClockTime()`, `Time`, `Gregorian` | Time and date display |
| 12/24-hour format, distance units | `System.getDeviceSettings()` | Time format and km/mi |
| Notification count | `System.getDeviceSettings().notificationCount` | Notifications field (number only) |
| Battery level | `System.getSystemStats().battery` | Battery ring |
| Steps, daily distance | `ActivityMonitor.getInfo()` | Steps and distance fields |
| Body Battery, heart rate | `Complications` (system complications) | Body Battery and heart rate fields |

- Body Battery and heart rate are read only when that field is selected. The application subscribes to change notifications for the selected value only in active mode. In low-power mode, the selected value is read once per minute without a subscription. This uses the `ComplicationSubscriber` permission, which is the only permission declared in `manifest.xml`.
- **Battery level and distance units**: the battery level is read only when the battery ring is enabled. The distance-unit preference may be read even when no distance field is selected. These values are used only for the display and are not stored or transmitted.
- **Notifications**: only the number of notifications is read. The watch face does not access notification contents, senders or applications.

## Settings

Settings (theme, bottom field, seconds and battery ring) are defined in `resources/settings/settings.xml` and stored as application properties on the watch. The watch face reads them and converts settings stored by an older version once. They contain display preferences and no personal information.

## Garmin platform services

The following are provided and controlled by Garmin, not by this application:

- The Connect IQ Store.
- The Garmin Connect and Connect IQ mobile apps, including how app settings are edited and synchronized between phone and watch.
- Device sensors, activity tracking and notification handling.
- Firmware.

The processing of data by these services is governed by Garmin's own terms and privacy policy. This project has no access to data held by Garmin.

## Changes

Any future change to the data handled by the watch face will be documented in this file and in [CHANGELOG.md](CHANGELOG.md).
