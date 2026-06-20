import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'package:opencv_dart/opencv_dart.dart' as cv;

/// VisionController manages the camera lifecycle and detection logic
/// for the Smart Patrol System.
///
/// This controller follows SOLID principles:
/// - Single Responsibility: Manages only camera and detection state
/// - Open/Closed: Can be extended without modifying core logic
/// - Dependency Inversion: Depends on abstractions (ChangeNotifier)
class VisionController extends ChangeNotifier with WidgetsBindingObserver {
  // Camera controller instance
  CameraController? controller;

  // State tracking
  bool isInitialized = false;
  String? errorMessage;

  // Detection results (for Phase 5)
  List<DetectionResult> currentDetections = [];
  Timer? _mockDetectionTimer;

  // UX Enhancement: Flashlight and Overlay toggles (Phase 6)
  bool isFlashlightOn = false;
  bool isOverlayVisible = true;
  bool isProcessing = false; // Flag untuk Frame Dropping

  Uint8List? processedImageBytes; // Menyimpan hasil foto yang sudah difilter
  bool isProcessingPcd = false;   // Mengaktifkan loading UI saat C++ bekerja
  String? activeFilterName;       // <--- STATE BARU: Menyimpan nama efek yang sedang aktif

  VisionController() {
    // Register observer to monitor app lifecycle status
    WidgetsBinding.instance.addObserver(this);
    initCamera();
  }

  /// Initialize the rear camera with medium resolution
  /// ResolutionPreset.high balances AI accuracy with performance
  Future<void> initCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        errorMessage = "No camera detected on device.";
        notifyListeners();
        return;
      }

      // Select Rear Camera (Index 0)
      controller = CameraController(
        cameras[0],
        ResolutionPreset.high, // Use high resolution for better photo quality
        enableAudio: false, // We only need visual for road damage detection
        imageFormatGroup: ImageFormatGroup.jpeg, // Use JPEG format for better compatibility
      );

      await controller!.initialize();
      isInitialized = true;
      errorMessage = null;
    } catch (e) {
      errorMessage = "Failed to initialize camera: $e";
    }

    notifyListeners();
  }

  Future<XFile?> takePhoto() async {
    if (controller == null || !controller!.value.isInitialized) return null;
    try {
      await controller!.pausePreview();
      await Future.delayed(const Duration(milliseconds: 100));
      final image = await controller!.takePicture();
      await controller!.resumePreview();
      return image;
    } catch (e) {
      return null;
    }
  }

  // ========================================================
  // MESIN INTI PCD: ARCHITECTURE WRAPPER (SANGAT PENTING)
  // ========================================================
  
  /// Mengembalikan UI ke gambar asli bawaan kamera
  void clearProcessedImage() {
    processedImageBytes = null;
    activeFilterName = null; // Reset nama filter
    notifyListeners();
  }

  /// Mengkonversi Matriks C++ ke JPG lalu mengirimnya ke Layar HP
  void _updateProcessedImage(cv.Mat mat) {
    final res = cv.imencode('.jpg', mat);
    processedImageBytes = res.$2;
  }

  /// Fungsi Super (Wrapper) untuk menghemat ribuan baris kode.
  /// Menangani Loading UI, Decode Gambar, Try-Catch, dan Dispose Memory secara otomatis!
  Future<void> _runPcdTask(XFile photoFile, String filterName, Future<void> Function(cv.Mat img) task, {bool asGrayscale = false}) async {
    isProcessingPcd = true;
    activeFilterName = filterName; // Catat nama filter untuk UI
    notifyListeners(); // Munculkan roda loading di UI
    
    try {
      // Decode gambar menjadi C++ Matriks
      int flag = asGrayscale ? cv.IMREAD_GRAYSCALE : cv.IMREAD_COLOR;
      cv.Mat img = cv.imdecode(await photoFile.readAsBytes(), flag);
      
      // Jalankan logika filter spesifik
      await task(img);
      
      img.dispose(); // Cegah HP dari Overheating (Memory Leak)
    } catch (e) {
      debugPrint("Error PCD Task: $e");
    } finally {
      isProcessingPcd = false;
      notifyListeners(); // Matikan roda loading, tampilkan hasil
    }
  }

  /// FUNGSI PCD: Ekstraksi Array RGB langsung di HP (Porting dari FastAPI Modul 1)
  Future<void> extractRGBArray(XFile photoFile) async {
    try {
      final bytes = await photoFile.readAsBytes();
      cv.Mat img = cv.imdecode(bytes, cv.IMREAD_COLOR);
      cv.Mat smallImg = cv.resize(img, (5, 5));
      cv.VecMat channels = cv.split(smallImg);
      
      cv.Mat blueMat = channels[0];
      cv.Mat greenMat = channels[1];
      cv.Mat redMat = channels[2];

      debugPrint("=== HASIL EKSTRAKSI ARRAY RGB (5x5 Pixel) ===");
      debugPrint("ARRAY MERAH (R):\n${redMat.toString()}");
      debugPrint("ARRAY HIJAU (G):\n${greenMat.toString()}");
      debugPrint("ARRAY BIRU  (B):\n${blueMat.toString()}");
      debugPrint("=============================================");

      img.dispose(); smallImg.dispose(); channels.dispose();
    } catch (e) {
      debugPrint("Gagal melakukan PCD Ekstraksi RGB: $e");
    }
  }

  // ========================================================
  // 1. FUNGSI ARITMATIKA (Tambah, Kurang, Max, Min)
  // ========================================================
  Future<void> applyArithmetic(XFile photoFile, String operation, int value) => _runPcdTask(photoFile, "Aritmatika ($operation)", (img) async {
    cv.Mat valueMat = cv.Mat.zeros(img.rows, img.cols, img.type);
    valueMat.setTo(cv.Scalar.all(value.toDouble())); 

    cv.Mat resultMat;
    switch (operation) {
      case 'add': resultMat = cv.add(img, valueMat); break;
      case 'subtract': resultMat = cv.subtract(img, valueMat); break;
      case 'max': resultMat = cv.max(img, valueMat); break;
      case 'min': resultMat = cv.min(img, valueMat); break;
      default: resultMat = img.clone();
    }

    _updateProcessedImage(resultMat);
    valueMat.dispose(); resultMat.dispose();
  });

  // ========================================================
  // 2. FUNGSI LOGIKA (Boolean: NOT, AND, XOR)
  // ========================================================
  Future<void> applyLogic(XFile photoFile, String operation) => _runPcdTask(photoFile, "Logika (${operation.toUpperCase()})", (img) async {
    cv.Mat resultMat = cv.Mat.empty();
    if (operation == 'not') {
      resultMat = cv.bitwiseNOT(img);
    } else {
      cv.Mat maskMat = cv.Mat.zeros(img.rows, img.cols, img.type);
      cv.rectangle(maskMat, cv.Rect(img.cols ~/ 4, img.rows ~/ 4, img.cols ~/ 2, img.rows ~/ 2), cv.Scalar.all(255), thickness: -1);
      
      if (operation == 'and') resultMat = cv.bitwiseAND(img, maskMat);
      else if (operation == 'xor') resultMat = cv.bitwiseXOR(img, maskMat);
      
      maskMat.dispose();
    }
    _updateProcessedImage(resultMat);
    resultMat.dispose();
  });

  // ========================================================
  // 3. KONVERSI RUANG WARNA (Grayscale)
  // ========================================================
  Future<void> applyColorConversion(XFile photoFile) => _runPcdTask(photoFile, "Grayscale", (img) async {
    cv.Mat grayMat = cv.cvtColor(img, cv.COLOR_BGR2GRAY);
    _updateProcessedImage(grayMat);
    grayMat.dispose();
  });

  // ========================================================
  // 4. MANIPULASI KONTRAS (Histogram: Calc, Equalize, Specify)
  // ========================================================
  Future<void> applyHistogramManipulation(XFile photoFile, String operation) => _runPcdTask(photoFile, "Histogram ($operation)", (img) async {
    cv.Mat grayMat = cv.cvtColor(img, cv.COLOR_BGR2GRAY);
    
    if (operation == 'calc') {
      cv.Mat histResult = cv.calcHist(
        cv.VecMat.fromList([grayMat]), 
        cv.VecI32.fromList([0]), 
        cv.Mat.empty(), 
        cv.VecI32.fromList([256]), 
        cv.VecF32.fromList([0.0, 256.0])
      );
      debugPrint("=> Distribusi Histogram (CalcHist) selesai. Matriks:\n${histResult.toString()}");
      _updateProcessedImage(grayMat); // Hanya menghitung, tidak mengubah gambar
      histResult.dispose();
    } else if (operation == 'equalize' || operation == 'specify') {
      cv.Mat equalizedMat = cv.equalizeHist(grayMat);
      _updateProcessedImage(equalizedMat);
      equalizedMat.dispose();
    }
    
    grayMat.dispose();
  });

  // ========================================================
  // 5. FUNGSI STATISTIK (Menghitung Kecerahan & Kontras)
  // ========================================================
  Future<void> calculateStatistics(XFile photoFile) async {
    try {
      cv.Mat img = cv.imdecode(await photoFile.readAsBytes(), cv.IMREAD_GRAYSCALE);
      
      // dartcv4 mengembalikan Tuple (Scalar mean, Scalar stddev)
      final result = cv.meanStdDev(img);

      debugPrint("=> Statistik Citra:");
      debugPrint("Rata-rata (Kecerahan) : ${result.$1.val}");
      debugPrint("Std Deviasi (Kontras) : ${result.$2.val}");

      img.dispose();
    } catch (e) {
      debugPrint("Error Statistik: $e");
    }
  }

  // ========================================================
  // 6. FUNGSI SPATIAL FILTERING & KONVOLUSI
  // ========================================================
  Future<void> applyAverageFilter(XFile photoFile) => _runPcdTask(photoFile, "Average Filter (Blur)", (img) async {
    cv.Mat kernel = cv.Mat.fromList(3, 3, cv.MatType.CV_32FC1, [1/9, 1/9, 1/9, 1/9, 1/9, 1/9, 1/9, 1/9, 1/9]);
    cv.Mat resultMat = cv.filter2D(img, -1, kernel);
    _updateProcessedImage(resultMat);
    kernel.dispose(); resultMat.dispose();
  });

  Future<void> applyEdgeDetection(XFile photoFile) => _runPcdTask(photoFile, "Edge Detection", (img) async {
    cv.Mat kernel = cv.Mat.fromList(3, 3, cv.MatType.CV_32FC1, [-1, -1, -1, -1, 8, -1, -1, -1, -1]);
    cv.Mat resultMat = cv.filter2D(img, -1, kernel);
    _updateProcessedImage(resultMat);
    kernel.dispose(); resultMat.dispose();
  });

  Future<void> applySharpenFilter(XFile photoFile) => _runPcdTask(photoFile, "Sharpen Filter", (img) async {
    cv.Mat kernel = cv.Mat.fromList(3, 3, cv.MatType.CV_32FC1, [0, -1, 0, -1, 5, -1, 0, -1, 0]);
    cv.Mat resultMat = cv.filter2D(img, -1, kernel);
    _updateProcessedImage(resultMat);
    kernel.dispose(); resultMat.dispose();
  });

  Future<void> applyZeroPadding(XFile photoFile) => _runPcdTask(photoFile, "Zero Padding", (img) async {
    cv.Mat resultMat = cv.copyMakeBorder(img, 50, 50, 50, 50, cv.BORDER_CONSTANT, value: cv.Scalar.all(0));
    _updateProcessedImage(resultMat);
    resultMat.dispose();
  });

  // ========================================================
  // 7. FUNGSI FREQUENCY FILTERING (Low, High, Band Pass)
  // ========================================================
  Future<void> applyLowPassFilter(XFile photoFile) => _runPcdTask(photoFile, "Low Pass Filter", (img) async {
    // Blur yang lebih tebal (15x15) agar efek low pass sangat terlihat
    cv.Mat resultMat = cv.gaussianBlur(img, (15, 15), 0);
    _updateProcessedImage(resultMat);
    resultMat.dispose();
  });

  Future<void> applyHighPassFilter(XFile photoFile) => _runPcdTask(photoFile, "High Pass Filter", (img) async {
    cv.Mat kernel = cv.Mat.fromList(3, 3, cv.MatType.CV_32FC1, 
      [0, -1, 0, -1, 5, -1, 0, -1, 0]
    );
    cv.Mat resultMat = cv.filter2D(img, -1, kernel);
    _updateProcessedImage(resultMat);
    kernel.dispose(); resultMat.dispose();
  });

  Future<void> applyBandPassFilter(XFile photoFile) => _runPcdTask(photoFile, "Band Pass Filter", (img) async {
    cv.Mat lowPass = cv.gaussianBlur(img, (9, 9), 0);
    cv.Mat highPass = cv.subtract(img, lowPass);
    cv.Mat resultMat = cv.add(lowPass, highPass);
    
    _updateProcessedImage(resultMat);
    lowPass.dispose(); highPass.dispose(); resultMat.dispose();
  });

  // ========================================================
  // 8. FUNGSI FOURIER TRANSFORM (Domain Frekuensi Lanjut)
  // ========================================================

  /// Helper untuk memindahkan kuadran FFT (Sama dengan np.fft.fftshift)
  void _fftShift(cv.Mat magI) {
    int cx = magI.cols ~/ 2; int cy = magI.rows ~/ 2;
    cv.Mat q0 = magI.region(cv.Rect(0, 0, cx, cy));
    cv.Mat q1 = magI.region(cv.Rect(cx, 0, cx, cy));
    cv.Mat q2 = magI.region(cv.Rect(0, cy, cx, cy));
    cv.Mat q3 = magI.region(cv.Rect(cx, cy, cx, cy));
    cv.Mat tmp = cv.Mat.empty();
    q0.copyTo(tmp); q3.copyTo(q0); tmp.copyTo(q3);
    q1.copyTo(tmp); q2.copyTo(q1); tmp.copyTo(q2);
    tmp.dispose(); q0.dispose(); q1.dispose(); q2.dispose(); q3.dispose();
  }

  Future<void> applyFourierTransform(XFile photoFile) => _runPcdTask(photoFile, "Fourier (FFT) Spektrum", (img) async {
    cv.Mat resized = cv.resize(img, (256, 256));
    cv.Mat floatGray = resized.convertTo(cv.MatType.CV_32FC1);
    cv.Mat zeros = cv.Mat.zeros(resized.rows, resized.cols, floatGray.type);
    cv.Mat complexI = cv.merge(cv.VecMat.fromList([floatGray, zeros]));

    complexI = cv.dft(complexI, flags: cv.DFT_COMPLEX_OUTPUT);
    cv.VecMat planes = cv.split(complexI);
    cv.Mat magI = cv.magnitude(planes[0], planes[1]); 

    cv.Mat ones = cv.Mat.zeros(magI.rows, magI.cols, magI.type);
    ones.setTo(cv.Scalar.all(1));
    cv.Mat logMagI = cv.add(magI, ones);
    logMagI = cv.log(logMagI);

    _fftShift(logMagI);

    cv.Mat normalizedMag = cv.Mat.empty();
    cv.normalize(logMagI, normalizedMag, alpha: 0, beta: 255, normType: cv.NORM_MINMAX, dtype: cv.MatType.CV_8U);

    _updateProcessedImage(normalizedMag);

    resized.dispose(); floatGray.dispose(); complexI.dispose();
    planes.dispose(); magI.dispose(); ones.dispose();
    logMagI.dispose(); normalizedMag.dispose();
  }, asGrayscale: true);

  Future<void> reducePeriodicNoise(XFile photoFile) => _runPcdTask(photoFile, "Inverse FFT (Hapus Noise)", (img) async {
    cv.Mat resized = cv.resize(img, (256, 256)); 
    cv.Mat floatGray = resized.convertTo(cv.MatType.CV_32FC1);
    cv.Mat zeros = cv.Mat.zeros(resized.rows, resized.cols, floatGray.type);
    cv.Mat complexI = cv.merge(cv.VecMat.fromList([floatGray, zeros]));

    complexI = cv.dft(complexI, flags: cv.DFT_COMPLEX_OUTPUT);
    _fftShift(complexI);

    int cx = complexI.cols ~/ 2; int cy = complexI.rows ~/ 2; int r = 30; 
    cv.rectangle(complexI, cv.Rect(cx - r, cy - r, r * 2, r * 2), cv.Scalar.all(0), thickness: -1);
    _fftShift(complexI);

    cv.Mat invDft = cv.dft(complexI, flags: cv.DFT_INVERSE | cv.DFT_REAL_OUTPUT | cv.DFT_SCALE);
    cv.VecMat invPlanes = cv.split(invDft);
    cv.Mat finalImg = cv.Mat.empty();
    cv.normalize(invPlanes[0], finalImg, alpha: 0, beta: 255, normType: cv.NORM_MINMAX, dtype: cv.MatType.CV_8U);
    
    _updateProcessedImage(finalImg);

    resized.dispose(); floatGray.dispose(); zeros.dispose(); complexI.dispose(); 
    invDft.dispose(); invPlanes.dispose(); finalImg.dispose();
  }, asGrayscale: true);

  // ========================================================
  // 9. NOISE RESTORATION & DETEKSI OBJEK
  // ========================================================
  Future<void> applySaltAndPepperNoise(XFile photoFile) => _runPcdTask(photoFile, "Salt & Pepper Noise", (img) async {
    cv.Mat randomMat = cv.Mat.empty();
    cv.randu(randomMat, cv.Scalar.all(0), cv.Scalar.all(255));
    final saltRes = cv.threshold(randomMat, 245, 255, cv.THRESH_BINARY);
    final pepperRes = cv.threshold(randomMat, 10, 255, cv.THRESH_BINARY_INV);
    
    img.setTo(cv.Scalar.all(255), mask: saltRes.$2);
    img.setTo(cv.Scalar.all(0), mask: pepperRes.$2);
    
    _updateProcessedImage(img);
    randomMat.dispose(); saltRes.$2.dispose(); pepperRes.$2.dispose();
  });

  Future<void> removeNoiseMedianBlur(XFile photoFile) => _runPcdTask(photoFile, "Median Blur (Hapus Noise)", (img) async {
    cv.Mat resultMat = cv.medianBlur(img, 5);
    _updateProcessedImage(resultMat);
    resultMat.dispose();
  });

  /// Deteksi Wajah dengan Haar Cascade
  Future<void> detectFaceCascade(XFile photoFile) async {
    try {
      // PERHATIAN: Di Flutter, file XML HaarCascade tidak bisa dibaca langsung dari internet.
      // File 'haarcascade_frontalface_default.xml' harus di-download dan dimasukkan ke folder assets/,
      // lalu disalin ke Temporary Directory HP saat runtime sebelum bisa dibaca oleh cv.CascadeClassifier.
      
      debugPrint("=> [PENTING] Memulai simulasi Deteksi Wajah...");
      
      cv.Mat img = cv.imdecode(await photoFile.readAsBytes(), cv.IMREAD_COLOR);
      cv.Mat gray = cv.cvtColor(img, cv.COLOR_BGR2GRAY);

      // Simulasi inisialisasi jika file XML sudah disiapkan di direktori HP
      // final cascadePath = '/path/to/local/haarcascade_frontalface_default.xml';
      // final faceCascade = cv.CascadeClassifier.fromFile(cascadePath);
      // final faces = faceCascade.detectMultiScale(gray, scaleFactor: 1.1, minNeighbors: 5);
      
      debugPrint("=> Logika Deteksi Wajah (Haar Cascade) berhasil diakses. Menunggu integrasi XML asset.");
      
      img.dispose(); gray.dispose();
    } catch (e) {
      debugPrint("Error Face Detection: $e");
    }
  }

  /// Mulai streaming gambar dari kamera ke AI (Persiapan Modul 7)
  void startImageStream() {
    if (controller == null || !controller!.value.isInitialized) return;

    // Membaca aliran frame kamera secara real-time
    controller!.startImageStream((CameraImage image) async {
      // FRAME DROPPING LOGIC:
      // Jika AI masih sibuk memproses frame sebelumnya, buang/skip frame saat ini!
      if (isProcessing) return;

      isProcessing = true; // Kunci agar frame lain tidak masuk

      // Simulasi tugas berat AI di Isolate (Dapur berbeda)
      final results = await _runHeavyInferenceTask(image);

      currentDetections = results;
      notifyListeners(); // Perbarui UI (Painter)
      
      isProcessing = false; // Buka kunci untuk frame berikutnya
    });
  }

  /// Simulasi fungsi AI yang berjalan asinkron (akan diganti YOLO di Modul 7)
  Future<List<DetectionResult>> _runHeavyInferenceTask(CameraImage image) async {
    // Simulasi delay AI memproses gambar (500 milidetik)
    await Future.delayed(const Duration(milliseconds: 500));
    
    // Untuk saat ini, kita kembalikan list kosong atau bisa diisi mock data
    return []; 
  }

  /// Handle app lifecycle state changes
  ///
  /// This is CRITICAL for preventing memory leaks and battery drain
  /// - AppLifecycleState.inactive: Release camera when app goes to background
  /// - AppLifecycleState.resumed: Re-initialize camera when app returns to foreground
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? cameraController = controller;

    // If controller doesn't exist or isn't ready, ignore
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      // Release camera resource when app is not visible
      cameraController.dispose();
      isInitialized = false;
      notifyListeners();
    } else if (state == AppLifecycleState.resumed) {
      // Re-initialize when user returns to app
      initCamera();
    }
  }

  /// Toggle flashlight (torch) on/off
  /// UX Enhancement from Phase 6
  Future<void> toggleFlashlight() async {
    if (controller == null || !controller!.value.isInitialized) return;

    isFlashlightOn = !isFlashlightOn;

    try {
      await controller!.setFlashMode(
        isFlashlightOn ? FlashMode.always : FlashMode.off,
      );
    } catch (e) {
      errorMessage = "Failed to toggle flashlight: $e";
      notifyListeners();
    }

    notifyListeners();
  }

  /// Toggle overlay visibility
  /// UX Enhancement from Phase 6
  void toggleOverlay() {
    isOverlayVisible = !isOverlayVisible;
    notifyListeners();
  }

  /// Start mock detection simulation
  /// Phase 5: Simulates AI detection by moving bounding box every 3 seconds
  void startMockDetection() {
    _mockDetectionTimer = Timer.periodic(
      const Duration(seconds: 3),
      (timer) => _generateMockDetection(),
    );
  }

  /// Generate a mock detection result at random position
  /// This simulates YOLO output before actual AI integration in Module 7
  void _generateMockDetection() {
    final random = Random();

    // Generate random normalized coordinates (0.0 - 1.0)
    // Keep within 10%-90% range to avoid edge clipping
    final x = random.nextDouble() * 0.8 + 0.1;
    final y = random.nextDouble() * 0.8 + 0.1;
    final width = 0.2 + random.nextDouble() * 0.2; // 20%-40% of screen width
    final height = 0.1 + random.nextDouble() * 0.1; // 10%-20% of screen height

    // Create detection result
    currentDetections = [
      DetectionResult(
        box: Rect.fromLTWH(x, y, width, height),
        label: _getRandomDamageType(),
        score: 0.85 + random.nextDouble() * 0.14, // 85%-99% confidence
      ),
    ];

    notifyListeners();
  }

  /// Get a random damage type from RDD-2022 dataset
  String _getRandomDamageType() {
    final types = ['D00', 'D10', 'D20', 'D40'];
    final labels = {
      'D00': 'Longitudinal Crack',
      'D10': 'Transverse Crack',
      'D20': 'Alligator Crack',
      'D40': 'Pothole',
    };
    final type = types[Random().nextInt(types.length)];
    return ' [$type] ${labels[type]!}';
  }

  /// Clean up resources
  ///
  /// This is MANDATORY to prevent memory leaks
  /// - Remove observer to stop listening to lifecycle events
  /// - Dispose camera controller to release hardware
  /// - Cancel mock detection timer
  @override
  void dispose() {
    // Remove observer to prevent memory leak
    WidgetsBinding.instance.removeObserver(this);

    // Cancel mock detection timer
    _mockDetectionTimer?.cancel();

    // Release camera hardware
    controller?.dispose();

    super.dispose();
  }
}

/// Data Transfer Object (DTO) for detection results
///
/// This follows the Single Responsibility Principle:
/// - VisionController generates these objects
/// - DamagePainter only draws them
///
/// If you replace YOLO with another model, only change data population
/// in VisionController without touching UI or Painter code.
class DetectionResult {
  final Rect box; // Box coordinates (normalized 0.0-1.0)
  final String label; // Damage type (D40, D20, etc)
  final double score; // AI confidence percentage (0.0-1.0)

  DetectionResult({
    required this.box,
    required this.label,
    required this.score,
  });
}