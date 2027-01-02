# Niskara Samayam — feature reconstruction plan

This project is a clean Flutter implementation. The legacy APK is a behaviour/reference source only; its compiled code is not copied.

## Reference inventory confirmed from NiskaraSamayam 1.5.0
- Seven masjid pages (Masjid 1–7) with independent settings.
- Prayer/azan and iqama events, including Fajr, Dhuhr, Asr, Maghrib, Isha and special Jumu'ah/Eid/Taraweeh/Tahajjud events.
- Per-event sound and vibration preferences.
- Alarm scheduling and a watchdog/foreground-service concept.
- Automatic silencer settings.
- Page settings and total page count.
- Hijri date correction.
- Fixed and live geolocation; Azan Time Charts source selection.
- Niyyath reminder, Tahajjud display, Friday preparation, Friday Dhuhr visibility controls.
- Qibla finder entry.
- User-facing sound assets exist in the APK archive, but they are reference material and are not copied into this project.

## New implementation requirements
1. Keep the existing Kerala prayer data integration and add an extensible time-source abstraction for chart/manual/live-location sources.
2. Add seven independent masjid profiles. Each profile stores name, description, location/time source, per-prayer offsets and iqama rules.
3. Implement prayer and iqama calculations as tested domain logic, not UI-only counters.
4. Persist settings locally and restore scheduled notifications after reboot where the platform permits.
5. Provide per-event alarm enablement, sound choice, vibration choice, notification controls, and automatic silencer windows.
6. Add Hijri correction and Friday/Tahajjud/Niyyath preferences.
7. Add Qibla screen with a clear platform capability/fallback message.
8. Add Quran navigation and a 604-page Mushaf reader using the supplied Quran CSV data and QCF page fonts. The reader must be reachable from the main navigation.
9. Keep Android, iOS and Web support honest: platform-specific alarm/background limitations must be surfaced rather than pretending identical behaviour.
10. Every visible control must have a working action; do not ship placeholder switches or dead menu items.

## Delivery gates
- Feature-by-feature implementation and unit tests.
- Android build and test run.
- Verify the APK contains the Quran reader entry point and all bundled required fonts/data.
- Verify seven masjid profiles, per-prayer iqama calculation, date correction, and settings persistence before calling the build complete.
