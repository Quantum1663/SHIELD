# Screenshots

These images are rendered from the real widgets with demo data by
`shield_app/screenshot_test/app_screenshots_test.dart`. After a UI change,
regenerate them from `shield_app/`:

```bash
flutter test screenshot_test --update-goldens
```

The test runs at 1080 x 2340 (a typical Android phone at 3x) and loads the
Roboto and Material Icons fonts that ship with the Flutter SDK, so text and
icons look as they do on a device.
