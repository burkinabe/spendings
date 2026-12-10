# Spendings

Application Flutter (Android et iOS) pour suivre ses dépenses, ses rentrées
d'argent, ce que l'on doit et ce qu'on nous doit. Les données restent sur
l'appareil et dans le Google Drive de l'utilisateur.

- Mission : [specs/mission.md](specs/mission.md)
- Stack technique : [specs/tech-stack.md](specs/tech-stack.md)
- Roadmap : [specs/roadmap.md](specs/roadmap.md)
- Base de données et migrations : [docs/database.md](docs/database.md)
- Rappels d'échéance (notifications locales) : [docs/due-reminders.md](docs/due-reminders.md)
- Export CSV : [docs/csv-export.md](docs/csv-export.md)
- Multi-devises : [docs/multi-currency.md](docs/multi-currency.md)
- Verrouillage de l'app : [docs/app-lock.md](docs/app-lock.md)

## Démarrer

Prérequis : Flutter 3.50 (stable) ; Android Studio pour Android, Xcode (macOS)
pour iOS.

```powershell
flutter pub get
```

```powershell
dart run build_runner build
```

```powershell
flutter run
```

Le code généré (`*.g.dart`, traductions) n'est pas versionné : `flutter pub get`
crée les traductions, `build_runner` le code Drift.

## Vérifier

```powershell
dart format lib test
```

```powershell
flutter analyze
```

```powershell
flutter test
```

La CI GitHub Actions ([.github/workflows/ci.yml](.github/workflows/ci.yml))
lance ces vérifications à chaque push et pull request, puis compile l'APK
Android ; le build iOS ne tourne que sur `main`.
