# Niskara Samayam — complete rebuild

Branch: `feature/complete-niskara-samayam`

This is a clean Flutter implementation informed by the legacy Niskara Samayam 1.5.0 APK and the supplied screenshots. Legacy compiled code is not copied.

## Product areas
- Prayer dashboard: daily prayer times, sunrise, live clock, next-prayer countdown, Hijri date, date adjustment, location selector.
- Seven masjid profiles: independent names, descriptions, selected time source and prayer/iqama adjustments.
- Iqama: per-prayer enablement and delay/explicit time, validated against the prayer time.
- Alerts: per-event azan/iqama/reminder enablement, sound, vibration, notification and quiet/silencer windows.
- Special events: Jumu'ah, Eid, Taraweeh, Tahajjud, Niyyath reminders and Friday preparation.
- Location/time source: fixed location, live location, Kerala dataset and extensible international/time-chart providers.
- Qibla: compass-based direction where supported, with calibration and permission guidance.
- Mushaf: 604 Madani pages using supplied QCF page fonts and Quran CSV datasets; page/juz/surah navigation, bookmarks and resume position.
- Settings: language, theme, page settings, Hijri correction, total page count and notification preferences.

## Engineering requirements
- Keep domain calculations separate from widgets and cover them with unit tests.
- Persist user settings and restore scheduled notifications on supported platforms.
- Avoid dead controls and placeholder success states.
- Respect platform differences: Android exact alarms/notification permission, iOS notification limits, and Web limitations.
- Never silently fabricate prayer times or Quran text. Validate source records and show source/availability.
- Preserve existing Kerala offline dataset integration.

## Release acceptance gates
1. All core settings persist across restart.
2. Seven profiles can be created/edited/switched independently.
3. Iqama calculations and date rollovers pass tests.
4. Alarm permissions and platform limitations are handled honestly.
5. Quran CSV mapping renders all 604 pages with matching fonts and no missing page assets.
6. Main navigation exposes Prayer, Mushaf, Qibla and Settings.
7. Flutter analyze, unit tests, Android release build and Web build pass.
