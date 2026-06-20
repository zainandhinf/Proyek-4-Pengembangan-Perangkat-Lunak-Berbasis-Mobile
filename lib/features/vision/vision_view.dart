import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'vision_controller.dart';
import 'damage_painter.dart';

/// VisionPage implements the layered stack architecture
/// for Smart Patrol System.
///
/// Architecture:
/// - Layer 1 (Bottom): CameraPreview - Live video feed from hardware
/// - Layer 2 (Top): CustomPaint - Digital overlay for detection boxes
///
/// This follows Separation of Concerns principle:
/// - VisionController: Manages camera lifecycle and detection logic
/// - VisionPage: Manages UI layout and user interactions
/// - DamagePainter: Manages drawing logic (Phase 4)
class VisionView extends StatefulWidget {
  const VisionView({super.key});

  @override
  State<VisionView> createState() => _VisionViewState();
}

class _VisionViewState extends State<VisionView> {
  // Initialize controller locally for this page
  late VisionController _visionController;

  @override
  void initState() {
    super.initState();
    _visionController = VisionController();

    // Start mock detection (Phase 5)
    _visionController.startMockDetection();
  }

  @override
  void dispose() {
    // MANDATORY: Disconnect camera when navigating away
    // This prevents memory leaks and battery drain
    _visionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Smart-Patrol Vision"),
        actions: [
          IconButton(
            icon: Icon(_visionController.isFlashlightOn ? Icons.flash_on : Icons.flash_off),
            onPressed: _visionController.toggleFlashlight,
          ),
          IconButton(
            icon: Icon(_visionController.isOverlayVisible ? Icons.visibility : Icons.visibility_off),
            onPressed: _visionController.toggleOverlay,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _visionController,
        builder: (context, child) {
          // Show loading if camera is initializing
          if (!_visionController.isInitialized) {
            return _buildLoadingState();
          }

          // Continue to Stack structure
          return _buildVisionStack();
        },
      ),
      // ==========================================
      // TOMBOL KAMERA (Jepret -> Pindah Halaman)
      // ==========================================
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final image = await _visionController.takePhoto();
          
          if (image != null && context.mounted) {
            // Bersihkan sisa gambar sebelumnya
            _visionController.clearProcessedImage();
            
            // Pindah ke Halaman Preview Foto
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PcdPreviewScreen(
                  imageFile: image,
                  controller: _visionController,
                ),
              ),
            );
          }
        },
        tooltip: 'Ambil Foto',
        child: const Icon(Icons.camera), 
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text("Mengkalibrasi Sensor Visual..."),
        ],
      ),
    );
  }

  /// Build the layered stack architecture
  ///
  /// This is the core of Vision architecture:
  /// - Stack with fit: StackFit.expand fills entire screen
  /// - Layer 1: CameraPreview with AspectRatio to prevent distortion
  /// - Layer 2: CustomPaint for digital overlay
  Widget _buildVisionStack() {
    return Stack(
      fit: StackFit.expand,
      children: [
        // LAYER 1: Hardware Preview
        // Use AspectRatio to prevent image distortion (PCD Connection)
        // Camera images often have different aspect ratios than screen
        // This ensures the image maintains correct proportions
        Center(
          child: AspectRatio(
            aspectRatio: 1 / _visionController.controller!.value.aspectRatio,
            child: CameraPreview(_visionController.controller!),
          ),
        ),

        // LAYER 2: Digital Overlay (Canvas)
        // This layer is transparent and sits exactly above camera
        // DamagePainter will draw detection boxes here (Phase 4)
        if (_visionController.isOverlayVisible)
          Positioned.fill(
            child: CustomPaint(
              painter: DamagePainter(
                _visionController.currentDetections,
              ), // Phase 4: Will be updated with detections
            ),
          ),
      ],
    );
  }
}

// =====================================================================
// HALAMAN 2: PREVIEW & MASTER MENU PCD
// =====================================================================
class PcdPreviewScreen extends StatelessWidget {
  final XFile imageFile;
  final VisionController controller;

  const PcdPreviewScreen({super.key, required this.imageFile, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Analisis PCD"),
        actions: [
          // Tombol Reset ke Foto Asli
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: "Reset ke Asli",
            onPressed: () {
              controller.clearProcessedImage();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto dikembalikan ke versi asli.')));
            },
          )
        ],
      ),
      
      // AREA PREVIEW FOTO
      body: Center(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, child) {
            // Animasi Loading saat C++ memproses
            if (controller.isProcessingPcd) {
              return const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text("Menjalankan Algoritma C++...", style: TextStyle(color: Colors.white)),
                ],
              );
            }

            return Stack(
              fit: StackFit.expand,
              children: [
                // LAYER 1: Gambar Interaktif
                InteractiveViewer(
                  panEnabled: true,
                  boundaryMargin: const EdgeInsets.all(20),
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: controller.processedImageBytes != null
                      ? Image.memory(controller.processedImageBytes!)
                      : Image.file(File(imageFile.path)),
                ),
                
                // LAYER 2: BADGE / LABEL FILTER AKTIF
                if (controller.activeFilterName != null && !controller.isProcessingPcd)
                  Positioned(
                    top: 20, // Jarak dari atas
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.8), // Warna tema tembus pandang
                          borderRadius: BorderRadius.circular(20), // Melengkung seperti pil
                          boxShadow: const [
                            BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))
                          ],
                        ),
                        child: Text(
                          "Efek Aktif: ${controller.activeFilterName}",
                          style: const TextStyle(
                            color: Colors.white, 
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),

      // TOMBOL MENU PCD
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPcdMenu(context),
        icon: const Icon(Icons.auto_fix_high),
        label: const Text("Terapkan PCD"),
      ),
    );
  }

  // ISI MASTER MENU
  void _showPcdMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text("Menu Fitur PCD OpenCV", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),

                // === 0. EKSTRAKSI DASAR ===
                const Divider(),
                const Text("0. Ekstraksi Dasar", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.document_scanner),
                  title: const Text('Ekstrak Array RGB (Console)'),
                  onTap: () {
                    Navigator.pop(sheetContext); 
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mengekstrak RGB... Cek Debug Console!')));
                    controller.extractRGBArray(imageFile);
                  },
                ),
                
                // === 1. ARITMATIKA ===
                const Divider(),
                const Text("1. Operasi Aritmatika", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.exposure_plus_1),
                  title: const Text('Tambah Terang (Add 50)'),
                  onTap: () {
                    Navigator.pop(sheetContext); 
                    controller.applyArithmetic(imageFile, 'add', 50);
                  },
                ),

                // === 2. LOGIKA ===
                const Divider(),
                const Text("2. Operasi Logika", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.invert_colors),
                  title: const Text('NOT (Inverse / Negatif)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyLogic(imageFile, 'not');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.crop_din),
                  title: const Text('AND (Masking Kotak)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyLogic(imageFile, 'and');
                  },
                ),

                // === 3. WARNA ===
                const Divider(),
                const Text("3. Konversi Warna", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.monochrome_photos),
                  title: const Text('Ubah ke Grayscale'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyColorConversion(imageFile);
                  },
                ),

                // === 4. HISTOGRAM ===
                const Divider(),
                const Text("4. Kontras (Histogram)", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high),
                  title: const Text('Ratakan Kontras (EqualizeHist)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyHistogramManipulation(imageFile, 'equalize');
                  },
                ),

                // === 5. STATISTIK ===
                const Divider(),
                const Text("5. Statistik Citra", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.analytics),
                  title: const Text('Hitung Statistik (Console)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Menghitung Statistik... Cek Debug Console!')));
                    controller.calculateStatistics(imageFile);
                  },
                ),

                // === 6. SPATIAL FILTERING ===
                const Divider(),
                const Text("6. Spatial Filtering", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.blur_linear),
                  title: const Text('Average Filter (Blur)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyAverageFilter(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.broken_image),
                  title: const Text('Edge Detection (Deteksi Tepi)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyEdgeDetection(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.details),
                  title: const Text('Sharpen Filter (Penajam)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applySharpenFilter(imageFile);
                  },
                ),

                // === 7. FREKUENSI FILTERING ===
                const Divider(),
                const Text("7. Filter Frekuensi", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.lens_blur),
                  title: const Text('Low Pass Filter (Gaussian)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyLowPassFilter(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.filter_center_focus),
                  title: const Text('High Pass Filter (Sharpen)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyHighPassFilter(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.waves),
                  title: const Text('Band Pass Filter'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyBandPassFilter(imageFile);
                  },
                ),

                // === 8. FOURIER TRANSFORM ===
                const Divider(),
                const Text("8. Fourier Transform", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.graphic_eq),
                  title: const Text('Spektrum Magnitude (FFT)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applyFourierTransform(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.speaker_notes_off),
                  title: const Text('Hapus Noise Periodik (Inverse FFT)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.reducePeriodicNoise(imageFile);
                  },
                ),

                // === 9. NOISE & DETEKSI ===
                const Divider(),
                const Text("9. Modul 16 Sept", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                ListTile(
                  leading: const Icon(Icons.grain),
                  title: const Text('Tambah Salt & Pepper Noise'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.applySaltAndPepperNoise(imageFile);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services),
                  title: const Text('Hapus Noise (Median Blur)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.removeNoiseMedianBlur(imageFile);
                  },
                ),
                
                const SizedBox(height: 30),
              ],
            ),
          ),
        );
      },
    );
  }
}