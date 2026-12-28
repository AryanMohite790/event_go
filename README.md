# Event.Go

Event.Go is a Flutter application for discovering events, organising communities, managing registrations and tickets, and connecting with other participants.

## Core features

- Account registration, login, profiles and EVG IDs
- Public, community and private events
- Community membership, join requests and role-based organiser tools
- Event registration, digital tickets, QR check-in and registration history
- Event analytics and certificate issuing/verification
- Stories, direct messaging, notifications and social posts
- Supabase-backed data, storage, row-level security and realtime updates

## Technology

- Flutter and Dart
- Supabase Auth, PostgreSQL, Storage, Row Level Security and Realtime
- image_picker for media selection
- mobile_scanner and qr_flutter for ticket workflows
- pdf and printing for certificate/document output
- flutter_map and latlong2 for map-based features

## Requirements

- Flutter SDK compatible with the Dart constraint in pubspec.yaml
- Android Studio or another supported Flutter development environment
- A configured Supabase project

## Setup

1. Clone the repository and open the project directory.
2. Install dependencies with `flutter pub get`.
3. Configure the Supabase project URL and publishable key using the application's Supabase setup.
4. Apply the SQL migrations in `supabase/migrations` to the matching Supabase project.
5. Run `flutter analyze` and `flutter test`.
6. Launch on a connected device or emulator with `flutter run`.

## Database and security

The application expects the database schema and storage buckets defined by its migrations. Apply migrations in order and keep Row Level Security enabled. Do not commit service-role keys, private credentials, signing keys, or other secrets to source control.

## Project status

Event.Go is under active development. Features should be validated against a configured Supabase project and on physical Android devices before a release. Static analysis and automated tests do not replace end-to-end checks of authentication, uploads, realtime updates, registration, payments, notifications, or QR check-in.

## Development checks

Before submitting changes, run:

```bash
flutter pub get
flutter analyze
flutter test
```
