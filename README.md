# mediassist_plus

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

# MediAssist Plus 💊

A Flutter-based smart medicine reminder application designed to help patients manage medications efficiently while keeping caregivers informed.

## Features

* Medicine reminder notifications
* Caregiver alert system
* Missed dose tracking
* Medicine stock management
* Repeat scheduling (Daily, Weekly, Monthly)
* Firebase cloud integration
* Real-time data synchronization
* User-friendly interface

## Technologies Used

* Flutter
* Dart
* Firebase Authentication
* Cloud Firestore
* Firebase Cloud Messaging
* Android Studio
* VS Code

## Project Modules

### Patient Module

* Add medicines
* Manage schedules
* Mark medicine as taken
* Track medicine stock

### Caregiver Module

* Receive missed medicine alerts
* Monitor patient adherence

### Reminder Module

* Alarm notifications
* Repeat scheduling
* Missed reminder detection

## System Architecture

Flutter App → Firebase Authentication → Cloud Firestore → Notification Service

## Installation & Setup

### Prerequisites

Before running the project, ensure the following are installed:

* Flutter SDK
* Android Studio
* VS Code (Optional)
* Firebase Account

### Clone Repository

```bash
git clone https://github.com/your-username/MediAssist_Plus.git
cd MediAssist_Plus
```

### Install Dependencies

```bash
flutter pub get
```

### Firebase Configuration

This repository does not include personal Firebase credentials.

To run the project:

1. Create a new Firebase project.
2. Enable Firebase Authentication.
3. Create a Cloud Firestore database.
4. Register your Android application in Firebase.
5. Download the `google-services.json` file.
6. Place the file inside:

```text
android/app/google-services.json
```

7. Generate your Firebase configuration:

```bash
flutterfire configure
```

8. Replace the generated `firebase_options.dart` file in the project.

### Run Application

```bash
flutter run
```

## Project Screenshots

Add screenshots of:

* Login Screen
* Dashboard
* Medicine Reminder
* Caregiver Alerts
* Stock Management

## Future Enhancements

* AI-based medication recommendations
* Voice reminders
* Doctor connectivity
* Health analytics dashboard

## Author

**Tejaswini**

B.Tech Computer Science Engineering

## Disclaimer

This project is developed for educational and learning purposes. Users must configure their own Firebase project and credentials before running the application.

