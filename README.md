# BI Exam – Exambro SMK Bakti Idhata

Cangkang Flutter yang memuat https://biexam.base44.app/ dalam WebView terkunci.

## Langkah build

1. Pasang Flutter SDK (+ Android Studio untuk Android, Xcode untuk iOS/Mac).
2. Buat proyek kosong:
   flutter create --org id.sch.baktiidhata --project-name biexam_exambro --platforms=android,ios biexam_exambro
3. Salin SEMUA isi folder ini ke dalam folder biexam_exambro (timpa file yang sama:
   pubspec.yaml, lib/main.dart, android/.../AndroidManifest.xml, MainActivity.kt).
4. Di dalam folder proyek:
   flutter pub get
   dart run flutter_launcher_icons
   dart run flutter_native_splash:create
5. Android (APK):  flutter build apk --release
   Hasil: build/app/outputs/flutter-apk/app-release.apk
   (Untuk Play Store: flutter build appbundle --release dan tanda tangani dengan keystore sendiri.)
6. iOS (Mac):
   - Buka ios/Runner/Info.plist, tambahkan:
       NSCameraUsageDescription = "Kamera dipakai untuk scan QR ujian"
       CFBundleDisplayName      = "BI Exam"
   - Jika error saat pod install, buka ios/Podfile dan set: platform :ios, '15.5'
   - flutter build ios --release, lalu Archive & distribusi lewat Xcode (butuh Apple Developer).

## Yang perlu diganti sebelum rilis
- lib/main.dart -> Cfg.fallbackPin (default 123456, WAJIB diganti)
- lib/main.dart -> Cfg.maxViolations dan Cfg.navHosts bila perlu
- Logo asli resolusi tinggi (>=1024px) ke assets/logo.png dan assets/logo_fg.png
