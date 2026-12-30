# Farm Maintenance Planner

An offline-first Android app for tracking agricultural equipment and scheduling
maintenance. Equipment and maintenance records are stored in an on-device
SQLite database. The app does not require an account, backend, or internet
connection.

## Features

- Add, edit, search, filter, inspect, and delete equipment.
- Create, edit, search, sort, filter, complete, reopen, and delete maintenance
  tasks.
- Dashboard counts are calculated from local records.
- Overdue detection compares local calendar dates; tasks due today and completed
  tasks are not overdue.
- Optional Android reminders one day before and on the due date, with a chosen
  reminder time and a daily overdue reminder.
- Android notification reminders are opt-in from Settings.
- SQLite foreign keys cascade equipment deletion to associated tasks.

## Run and build

Install Flutter 3.14 or newer with Android tooling, then from this directory run:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

The release APK is written to
`build/app/outputs/flutter-apk/app-release.apk`. The Android application ID is
`com.farm.maintenanceplanner`.

## Data and notification notes

All records are local to the device and are not uploaded. Notifications are
scheduled locally using the device time zone. Android notification permission
is requested when reminders are enabled; scheduled delivery may be affected by
device power-management policies and notification permission settings.
