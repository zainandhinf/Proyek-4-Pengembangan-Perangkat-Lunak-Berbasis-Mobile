# Smart Patrol Vision (logbook_app_031)

Aplikasi Flutter terintegrasi dengan Native C++ OpenCV (`dartcv4`) untuk pengolahan citra digital (PCD) dan simulasi deteksi kerusakan jalan secara *real-time*.

## Persyaratan Sistem (Prerequisites)

Karena aplikasi ini melakukan kompilasi kode C++ secara native menggunakan *Dart Native Assets*, pastikan sistem Anda memenuhi persyaratan berikut sebelum melakukan *build*:
* **Flutter SDK** (Versi terbaru yang mendukung *Native Assets*).
* **Android Studio**, dengan komponen SDK Tools berikut terinstal:
    * Android NDK (Disarankan versi `28.x` atau LTS yang stabil).
    * CMake (Disarankan versi `3.22.1` atau yang dikenali oleh *Dart compiler*).
* Koneksi internet yang stabil tanpa pemblokiran GitHub (untuk mengunduh *library* inti OpenCV C++ ~95MB saat *build* pertama kali).

## Panduan Instalasi & Konfigurasi (Khusus Windows)

Proses kompilasi OpenCV di Windows seringkali terhambat oleh masalah *Environment Variables*. Ikuti langkah-langkah berikut secara berurutan untuk memastikan proses *build* berjalan lancar:
### 1. Konfigurasi NDK di `local.properties`
Sistem *build* Android (Gradle) memerlukan lokasi presisi dari NDK Anda. Buka file `android/local.properties` di dalam proyek Anda dan tambahkan baris berikut di paling bawah (sesuaikan *path* dengan lokasi NDK di laptop Anda):

```properties
ndk.dir=D:\\Tools\\android-sdk\\ndk\\28.2.13676358
```

### 2. Daftarkan CMake ke System PATH Windows
Compiler Dart (melalui native_toolchain_cmake) membutuhkan CMake untuk merakit C++. Anda wajib mendaftarkannya ke dalam Environment Variables Windows.

1. Buka Environment Variables di Windows.
2. Cari variabel Path di User variables, lalu klik Edit.
3. Tambahkan path menuju folder bin CMake Anda. Contoh:D:\Tools\android-sdk\cmake\3.22.1\bin
4. Pindahkan entri tersebut ke urutan teratas agar diprioritaskan oleh sistem.

### 3. Penanganan Ninja Build System
Jika compiler masih mengeluarkan error Failed to find ninja version, Anda dapat menggunakan trik bypass berikut:

1. Cari file ninja.exe di dalam folder bin CMake Anda.
2. Salin (copy) file tersebut dan tempel (paste) langsung ke dalam folder bin instalasi Flutter Anda (bersebelahan dengan flutter.bat).

### 4. Eksekusi Build
Setelah semua konfigurasi di atas selesai, wajib lakukan Restart pada VS Code atau Laptop Anda agar Windows menyegarkan PATH. Kemudian, jalankan perintah berikut di terminal:

```
flutter clean
flutter pub get
flutter run
```