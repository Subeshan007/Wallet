# Wallet — Secure Family Document Manager# Wallet - Secure Family Document Management App



A Flutter app to securely store, manage, and share your family documents with encrypted local storage, optional encrypted cloud backups, and a smooth, modern UI.A Flutter application for securely managing family documents with Firebase authentication and **local encrypted storage**.


## 📱 Download Wallet App
You can download the latest version of the app below:

👉 [Download APK](https://github.com/Subeshan007/Wallet/releases/latest/download/app-release.apk)


- Platform: Android (iOS scaffold included)> **💰 100% FREE** - Uses Firebase Free Tier + Local Device Storage!

- State/Navigation: Provider + GoRouter

- Cloud: Firebase (Auth, Firestore, Messaging)---

- Sign-in: Google Sign-In

- Backups: Google Drive App Data (encrypted)## ✨ Features

- PDF/Image: Upload, preview, print, and share

- ✅ **Google Sign-In** - Secure authentication

Creator: Subeshan • © 2025- ✅ **Family Member Management** - Add and manage family members

- ✅ **Document Upload** - Camera or gallery

---- ✅ **AES-256 Encryption** - All documents encrypted

- ✅ **Local Storage** - Documents stored securely on device

## Features- ✅ **Document Preview & Printing** - View and print PDFs

- ✅ **Document Sharing** - Share securely

- Google Sign-In with robust auth handling- ✅ **Expiry Tracking** - Set expiry dates with notifications

- Family member profiles with avatar and document lists- ✅ **Search** - Find documents quickly

- Upload images or PDFs; preview PDFs in-app- ✅ **Material 3 UI** - Modern design

- AES-256 encryption at rest (local files)

- Optional encrypted cloud backup/restore (Drive App Data)---

- Optional cloud-protected key for seamless restore

- Expiry reminders for documents (local notifications)## 🏗️ Architecture

- Auto-backup on upload (when enabled)

- Smooth transitions and Hero animations```

- Light/Dark themes with high-contrast dark modelib/

├── services/

## Screenshots│   ├── auth_service.dart              # Firebase Authentication

│   ├── firestore_service.dart         # Database (metadata)

Add screenshots here (optional):│   ├── local_storage_service.dart     # Local file storage

- assets/screenshots/dashboard.png│   ├── encryption_service.dart        # AES-256 encryption

- assets/screenshots/member_details.png│   └── notification_service.dart      # Push notifications

- assets/screenshots/document_preview.png├── repositories/

│   ├── user_repository.dart

## Tech Stack│   └── document_repository.dart

├── viewmodels/                        # State management (Provider)

- Flutter 3, Dart 3├── screens/                           # 8 screens

- Firebase: Core, Auth, Firestore, Messaging└── widgets/                           # Reusable components

- Google Sign-In, Google Drive App Data (HTTP API)```

- Provider, GoRouter

- Encryption: flutter_secure_storage, encrypt---

- Notifications: flutter_local_notifications, timezone

- Files: image_picker, file_picker, printing, pdf, share_plus## 🔐 Security



## Project structure1. **AES-256 Encryption** - Documents encrypted before storage

2. **Flutter Secure Storage** - Encryption keys protected

```3. **Firebase Rules** - Users can only access their data

lib/4. **Local Private Storage** - Files in app's private directory

  config/        # theme, router, transitions5. **HTTPS Only** - Secure Firebase communication

  models/        # data models

  repositories/  # app data layer (Firestore/Storage/Drive glue)---

  services/      # auth, firestore, storage, backup, encryption

  viewmodels/    # state holders (Provider)## 💰 Cost: $0/month

  widgets/       # reusable widgets

  screens/       # UI screens### Firebase (Free)

```- Authentication: Unlimited Google Sign-In

- Firestore: 1GB storage, 50K reads/day

## Prerequisites- Cloud Messaging: Unlimited



- Flutter SDK 3.x installed### Local Storage (Free)

- Android SDK + platform tools- Unlimited (limited by device storage)

- A Firebase project (Android app configured)- No bandwidth costs

- Google Cloud project for Drive App Data (same project as Firebase)- No cloud storage fees



## Local setup---



1) Install dependencies## 🚀 Quick Setup



```powershell### 1. Install Dependencies

flutter pub get```bash

```flutter pub get

```

2) Configure Firebase

### 2. Configure Firebase

- Ensure `lib/firebase_options.dart` exists. If not, configure using FlutterFire:

#### Android:

```powershell1. Create Firebase project at [console.firebase.google.com](https://console.firebase.google.com)

# Optional: if you need to (requires Firebase CLI & FlutterFire CLI)2. Add Android app

flutterfire configure3. Download `google-services.json` → `android/app/google-services.json`

```4. Enable **Authentication** (Google Sign-In)

5. Enable **Cloud Firestore**

- Android: Place `android/app/google-services.json` from Firebase Console.6. Enable **Cloud Messaging**

- Enable Email/Password (optional) and Google Sign-In in Firebase Auth.

- Create a Cloud Firestore database (production or test mode).#### iOS:

1. Add iOS app in Firebase

3) Enable Google Drive API (for backup/restore)2. Download `GoogleService-Info.plist` → `ios/Runner/GoogleService-Info.plist`

3. Open `ios/Runner.xcworkspace` in Xcode

- In Google Cloud Console (same project):4. Drag `GoogleService-Info.plist` into Runner folder

  - Enable “Google Drive API”.

  - In OAuth consent screen, add test users (your Google account) and publish in testing mode.### 3. Deploy Firestore Rules

```bash

4) Run the appfirebase deploy --only firestore:rules

```

```powershell

flutter runOr copy from `firestore.rules` to Firebase Console.

```

### 4. Run the App

## Build```bash

flutter run

Release APK:```



```powershell---

flutter build apk

```## 📱 How It Works



Split-ABI APKs (smaller downloads):### Upload Flow:

```

```powershellPhoto → Encrypt (AES-256) → Save to Local Storage → Metadata to Firestore

flutter build apk --split-per-abi```

```

### Download Flow:

App bundle (Play Store):```

Firestore (get metadata) → Read from Local Storage → Decrypt → Display

```powershell```

flutter build appbundle

```### Storage Location:

- **Android**: `/data/data/com.example.wallet/app_flutter/encrypted_documents/`

Artifacts:- **iOS**: `Library/Application Support/encrypted_documents/`

- APK: `build/app/outputs/flutter-apk/app-release.apk`

- AAB: `build/app/outputs/bundle/release/app-release.aab`---



## Configuration## 📦 Key Dependencies



- Theme: `lib/config/theme.dart````yaml

- Router: `lib/config/router.dart`# Firebase

- Transitions: `lib/config/transitions.dart`firebase_core, firebase_auth, cloud_firestore, firebase_messaging

- Notifications: `lib/services/notification_service.dart`

- Encryption: `lib/services/encryption_service.dart`# Security

- Cloud backup: `lib/services/cloud_backup_service.dart`encrypt, flutter_secure_storage



## Privacy & Security# Storage

path_provider, path

- Documents are encrypted locally with AES-256.

- Optional encrypted backups to Google Drive App Data; files remain unreadable outside the app.# UI/Navigation

- Optional cloud-protected key stores the encryption key in Drive App Data to restore across reinstalls. Disable in Settings if undesired.provider, go_router, image_picker



## Troubleshooting# Documents

printing, pdf, share_plus

- Stuck on sign-in: ensure test user is added to the OAuth consent screen and Drive API is enabled.```

- Notifications: grant notification permission on Android 13+.

- PDF preview: ensure storage permission granted when selecting files; use the in-app picker.---



## Roadmap (suggested)## 🗂️ Project Structure



- iOS support```

- Biometric lock for app openWallet/

- Auto-rotate/auto-crop for document photos├── lib/

- Multi-account family sharing│   ├── main.dart

│   ├── config/

## License│   ├── models/

│   ├── services/

Add a LICENSE file for the repository (MIT/Apache-2.0/etc.).│   ├── repositories/

│   ├── viewmodels/

---│   ├── screens/

│   └── widgets/

## Publish to GitHub├── android/

│   └── app/

You can push this project to your GitHub account with either GitHub CLI or plain Git.│       └── google-services.json     # Add this

├── ios/

Option A — GitHub CLI (recommended):│   └── Runner/

│       └── GoogleService-Info.plist # Add this

```powershell├── firestore.rules

# If not installed, see https://cli.github.com/ and install gh└── pubspec.yaml

# Authenticate once```

gh auth login

---

# From project root

git init## 🔧 Troubleshooting

git add .

git commit -m "Initial commit: Wallet app"### Firebase Auth Not Working

- **Android**: Add SHA-1 fingerprint

# Create a private repo (change to public if desired)  ```bash

# Replace YOUR_USERNAME with your GitHub username  cd android && ./gradlew signingReport

gh repo create YOUR_USERNAME/wallet --private --source . --remote origin --push  ```

```  Add to Firebase Console → Project Settings



Option B — Create repo on GitHub website, then:- **iOS**: Verify `GoogleService-Info.plist` in Xcode project



```powershell### Documents Not Saving

# Replace URL with your repo's HTTPS URL- Check permissions in `AndroidManifest.xml`

git init- Verify encryption service is initialized

git add .

git commit -m "Initial commit: Wallet app"### Build Errors

git branch -M main```bash

git remote add origin https://github.com/YOUR_USERNAME/wallet.gitflutter clean

git push -u origin mainflutter pub get

```flutter run

```

Tips:

- Ensure sensitive keys are not committed. Firebase JSON is safe for client apps, but never commit service account keys.---

- Consider adding a LICENSE and updating this README with screenshots.

## 📊 Storage Size Tracking

The app includes built-in storage tracking:
- View total storage used in Settings
- Shows size in human-readable format (KB/MB/GB)
- Clear all documents option (with confirmation)

---

## 🎯 Supported Document Types

- **Aadhaar Card**
- **PAN Card**
- **Passport**
- **Driving License**
- **Birth Certificate**
- **Voter ID**
- **Insurance**
- **Bank Statements**
- **Custom Types**

---

## 📸 Features in Detail

### Document Management
- Upload from camera or gallery
- Set document type and expiry date
- Add notes/descriptions
- Search by filename or type

### Family Members
- Add unlimited family members
- Profile photos
- Relationship tracking
- Individual document folders

### Notifications
- Expiry reminders (configurable)
- Document upload confirmations
- Security alerts

### Sharing
- Share encrypted documents
- One-time sharing keys
- Share via any app

---

## 🔄 Data Backup

**Important**: Documents are stored locally. To backup:

1. **Manual Backup**:
   - Share all documents to cloud storage (Google Drive, etc.)
   - Firestore metadata is automatically backed up by Firebase

2. **App Data Backup** (Android):
   - Enable in Android settings
   - Includes encrypted documents and metadata

3. **iCloud Backup** (iOS):
   - Automatically backs up app data if enabled

---

## 🛡️ Privacy & Security

- ✅ Documents never leave device unencrypted
- ✅ Encryption keys stored in secure hardware (when available)
- ✅ No cloud storage providers can read your documents
- ✅ You own your data completely
- ✅ Open source - verify the code yourself

---

## 📚 Additional Resources

- **Firebase Setup**: See [FIREBASE_SETUP.md](FIREBASE_SETUP.md)
- **Firebase Console**: https://console.firebase.google.com
- **Flutter Docs**: https://docs.flutter.dev

---

## 🆘 Support

- Check Firebase Console for auth/database errors
- Use `flutter logs` to see detailed error messages
- Ensure Firebase is properly configured
- Verify `google-services.json` / `GoogleService-Info.plist` are in place

---

## 📄 License

This project is open source and available for educational purposes.

---

## 🎉 Summary

✅ **100% Free** - No subscriptions or cloud costs  
✅ **Private & Secure** - Documents encrypted on your device  
✅ **Easy Setup** - Just add Firebase config files  
✅ **Full Featured** - Everything you need for document management  
✅ **Offline First** - Works without internet (after initial setup)  

**Perfect for**: Personal document management, family records, secure file storage

---

Made with ❤️ using Flutter
