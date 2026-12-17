# Flutter `No MaterialLocalizations found` Error

## What happened

When opening the violence classification page in the Flutter web app, Flutter
reported:

```text
No MaterialLocalizations found.
AppBar widgets require MaterialLocalizations to be provided by a Localizations widget ancestor.
```

The stack trace pointed to the `AppBar` in
`frontend/lib/features/detection/violence_predictor_page.dart`.

## Cause

The application root in `frontend/lib/main.dart` uses `MaterialApp.router` from
the `material_ui` package. The violence classification page was importing
`AppBar`, `Scaffold`, and other Material widgets from Flutter's separate
`package:flutter/material.dart` library.

Those two Material libraries provide different localization types. As a result,
the Flutter `AppBar` could not find the `MaterialLocalizations` supplied by the
app's `material_ui` root.

## Fix

Use the same Material library throughout the app. The violence classification
page now imports:

```dart
import 'package:material_ui/material_ui.dart';
```

This makes its `AppBar`, `Scaffold`, and other Material widgets use the matching
localizations from the `material_ui` `MaterialApp`.

## After changing the import

Hot restart the Flutter app by pressing **`R`** in the terminal running
`flutter run`, or stop and start it again:

```powershell
cd frontend
flutter run -d chrome
```

For future pages, avoid mixing `package:material_ui/material_ui.dart` with
`package:flutter/material.dart`. If migrating the whole application to Flutter's
built-in Material library, change the app root and all Material widget imports
together.
