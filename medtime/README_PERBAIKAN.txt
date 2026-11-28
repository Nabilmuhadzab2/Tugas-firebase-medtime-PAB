PERBAIKAN PROJECT MEDTIME

Perbaikan yang dilakukan:
- Menyamakan nama package menjadi medtime.
- Memperbaiki nama/path file colors.dart, field.dart, edit_profile_screen.dart.
- Memperbaiki import halaman akun, jadwal, home, dan konstanta.
- Membuat helper snackbar yang sebelumnya di-import tetapi tidak tersedia.
- Memperbaiki generic StreamBuilder yang memiliki tanda > berlebih.
- Menambahkan dependency Firebase, Google Fonts, intl, image_picker, dan Firebase Messaging yang dipakai oleh source.

CARA MENJALANKAN:
1. Buat project Flutter baru:
   flutter create medtime
2. Salin folder lib dari paket ini ke folder project baru (replace folder lib).
3. Ganti pubspec.yaml project baru dengan pubspec.yaml dari paket ini.
4. Jalankan:
   flutter clean
   flutter pub get
5. Pastikan konfigurasi Firebase untuk Android sesuai project Firebase milikmu.
   File lib/firebase_options.dart yang disertakan berisi konfigurasi dari source awal.
6. Jalankan:
   flutter run

CATATAN:
- Arsip awal hanya berisi folder lib dan pubspec.yaml; tidak menyertakan android/, ios/, web/, atau konfigurasi Gradle.
- Video rujukan berjudul "Studi Kasus Medtime (Firebase + Flutter)". Source yang diperbaiki mempertahankan konsep MedTime dan Firebase yang tampak pada source awal. Saya tidak mengubah alur/fitur menjadi aplikasi lain.
- Agar Firebase berjalan, aktifkan Email/Password Authentication, Cloud Firestore, dan Firebase Messaging pada project Firebase. Untuk Android, pasang google-services.json pada android/app/ dan ikuti konfigurasi FlutterFire/Gradle yang sesuai versi Flutter.
