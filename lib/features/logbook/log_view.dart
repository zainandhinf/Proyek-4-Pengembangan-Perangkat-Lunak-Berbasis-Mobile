/// Halaman utama LogBook (Dashboard)
///
/// Bertanggung jawab untuk:
/// 1. Menampilkan daftar log (data dari controller)
/// 2. Menjalankan inisialisasi database (Hive + MongoDB)
/// 3. Menampilkan status koneksi (Online / Offline)
/// 4. Navigasi ke halaman Editor (Tambah/Edit Log)
/// 5. Menyediakan fitur pencarian (search)
/// 6. Menerapkan Role-Based Access Control (RBAC) di UI
/// 7. Menampilkan kategori, markdown, dan metadata log
///
/// Prinsip arsitektur:
/// - Termasuk dalam Layer Presentation (UI Layer)
/// - Tidak mengandung business logic berat
/// - Semua logic utama didelegasikan ke Controller
///
/// Pola yang digunakan:
/// - Reactive UI → ValueListenableBuilder
/// - Offline-first indicator (UI aware terhadap koneksi)
/// - Clean separation: UI ↔ Controller ↔ Service

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:logbook_app_031/features/logbook/log_controller.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:logbook_app_031/features/onboarding/onboarding_view.dart';
import 'package:logbook_app_031/services/mongo_service.dart';
import 'package:logbook_app_031/helpers/log_helper.dart';
import 'package:logbook_app_031/services/access_control_service.dart';
import 'package:logbook_app_031/features/logbook/log_editor_page.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:logbook_app_031/features/vision/vision_view.dart';

class LogView extends StatefulWidget {
  /// Data user yang sedang login
  /// Digunakan untuk:
  /// - Filtering akses (RBAC)
  /// - Menentukan ownership log
  /// - Menentukan teamId saat load data
  final Map<String, dynamic> currentUser;

  const LogView({super.key, required this.currentUser});

  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  /// Controller utama (business logic handler)
  final LogController _controller = LogController();

  /// Controller input (legacy, sekarang lebih banyak dipakai di editor page)
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  /// State kategori default
  String _selectedCategory = "Pribadi";

  /// State loading (untuk indikator spinner)
  bool _isLoading = false;

  /// State koneksi (offline/online indicator)
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();

    /// Setup locale timeago ke Bahasa Indonesia
    timeago.setLocaleMessages('id', timeago.IdMessages());

    /// Jalankan inisialisasi database setelah frame pertama
    /// Menghindari UI freeze saat build pertama
    Future.microtask(() => _initDatabase());
  }

  /// Navigasi ke halaman editor (Tambah/Edit)
  ///
  /// Parameter:
  /// - log → jika ada berarti edit mode
  /// - index → posisi data di list
  void _goToEditor({LogModel? log, int? index}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LogEditorPage(
          log: log,
          index: index,
          controller: _controller,
          currentUser: widget.currentUser,
        ),
      ),
    );
  }

  /// Inisialisasi database (Offline-First Strategy)
  ///
  /// Alur:
  /// 1. Set loading = true
  /// 2. Coba koneksi ke MongoDB
  /// 3. Load data via controller (Hive + Cloud)
  /// 4. Jika gagal → aktifkan mode offline
  /// 5. Matikan loading
  ///
  /// Catatan:
  /// - UI hanya trigger, semua logic di Controller
  Future<void> _initDatabase() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _isOffline = false;
    });

    try {
      await LogHelper.writeLog(
        "UI: Memulai inisialisasi database...",
        source: "log_view.dart",
      );

      /// Koneksi ke MongoDB (dengan timeout)
      await MongoService().connect().timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw Exception(
          "Koneksi Cloud Timeout. Periksa sinyal/IP Whitelist.",
        ),
      );

      /// Load data (Offline-First via controller)
      await _controller.loadLogs(widget.currentUser['teamId']);

      await LogHelper.writeLog(
        "UI: Data berhasil dimuat dari Hive + Cloud",
        source: "log_view.dart",
      );
    } catch (e) {
      /// Aktifkan mode offline
      setState(() => _isOffline = true);

      await LogHelper.writeLog(
        "Koneksi Gagal: Mode Luring - $e",
        source: "log_view.dart",
        level: 1,
      );

      /// Feedback ke user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Bekerja dalam Mode Luring (Offline)"),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Format timestamp menjadi "time ago"
  ///
  /// Contoh:
  /// - "2 menit yang lalu"
  /// - "1 jam yang lalu"
  String _formatTimestamp(String dateStr) {
    try {
      DateTime dt = DateTime.parse(dateStr);
      return timeago.format(dt, locale: 'id');
    } catch (e) {
      return dateStr;
    }
  }

  /// Generate greeting berdasarkan waktu
  ///
  /// Digunakan untuk personalisasi UI
  String _getGreeting() {
    var hour = DateTime.now().hour;
    if (hour < 11) return "Selamat Pagi";
    if (hour < 15) return "Selamat Siang";
    if (hour < 18) return "Selamat Sore";
    return "Selamat Malam";
  }

  /// Mapping kategori → warna UI
  ///
  /// Digunakan untuk visual differentiation
  Color _getCategoryColor(String category) {
    switch (category) {
      case "Mechanical":
        return Colors.green[100]!;
      case "Electronic":
        return Colors.blue[100]!;
      case "Software":
        return Colors.orange[100]!;
      default:
        return Colors.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      /// =========================
      /// APP BAR
      /// =========================
      appBar: AppBar(
        title: Text("LogBook: ${widget.currentUser['username']}"),

        /// Indicator offline mode
        bottom: _isOffline
            ? PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Container(
                  color: Colors.red,
                  height: 30,
                  alignment: Alignment.center,
                  child: const Text(
                    "OFFLINE MODE - Periksa Koneksi Internet",
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              )
            : null,

        centerTitle: true,
        backgroundColor: Colors.blueGrey,
        foregroundColor: Colors.white,

        /// Logout action
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              /// Dialog konfirmasi logout
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Konfirmasi Logout'),
                  content: const Text(
                    'Apakah Anda yakin? Data yang belum disimpan akan hilang.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);

                        /// Reset navigation ke onboarding
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const OnBoardingView(),
                          ),
                          (route) => false,
                        );
                      },
                      child: const Text(
                        'Ya, Keluar',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),

      /// =========================
      /// BODY
      /// =========================
      body: RefreshIndicator(
        onRefresh: _initDatabase,
        child: Column(
          children: [
            /// SEARCH BAR
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: TextField(
                onChanged: (value) => _controller.searchLogs(value),
                decoration: const InputDecoration(
                  labelText: "Cari Catatan...",
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),

            /// LIST LOG (Reactive UI)
            Expanded(
              child: ValueListenableBuilder<List<LogModel>>(
                valueListenable: _controller.filteredLogs,
                builder: (context, currentLogs, child) {
                  /// LOADING STATE
                  if (_isLoading) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text("Menghubungkan ke MongoDB Atlas..."),
                        ],
                      ),
                    );
                  }

                  /// EMPTY STATE
                  if (currentLogs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/images/empty_log.png',
                            width: 200,
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            "Belum ada aktivitas hari ini?",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Text("Mulai catat kemajuan proyek Anda!"),

                          /// CTA ke Editor
                          ElevatedButton.icon(
                            onPressed: () => _goToEditor(),
                            icon: const Icon(Icons.add_task),
                            label: const Text("BUAT CATATAN PERTAMA"),
                          ),
                        ],
                      ),
                    );
                  }

                  /// LIST VIEW
                  return ListView.builder(
                    itemCount: currentLogs.length,
                    itemBuilder: (context, index) {
                      final log = currentLogs[index];

                      /// Cek ownership
                      final bool isOwner =
                          log.authorId == widget.currentUser['uid'];

                      /// Filter log privat
                      if (!log.isPublic && !isOwner) {
                        return const SizedBox.shrink();
                      }

                      /// RBAC check
                      final bool canDelete = AccessControlService.canPerform(
                        widget.currentUser['role'],
                        AccessControlService.actionDelete,
                        isOwner: isOwner,
                      );

                      final bool canEdit = AccessControlService.canPerform(
                        widget.currentUser['role'],
                        AccessControlService.actionUpdate,
                        isOwner: isOwner,
                      );

                      /// ITEM CARD
                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getCategoryColor(log.category),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: canEdit
                              ? () => _goToEditor(log: log, index: index)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                /// HEADER: TITLE + ACTION
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    /// TITLE
                                    Expanded(
                                      child: Text(
                                        log.title,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),

                                    /// ACTION BUTTONS
                                    Row(
                                      children: [
                                        if (canEdit)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.edit,
                                              size: 20,
                                            ),
                                            onPressed: () => _goToEditor(
                                              log: log,
                                              index: index,
                                            ),
                                          ),
                                        if (canDelete || isOwner)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete,
                                              size: 20,
                                            ),
                                            onPressed: () async {
                                              await _controller.removeLog(
                                                index,
                                                widget.currentUser['role'],
                                                widget.currentUser['uid'],
                                              );
                                            },
                                          ),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                /// CATEGORY CHIP
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    log.category,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),

                                const SizedBox(height: 10),

                                /// CONTENT (LIMIT BIAR RAPI)
                                MarkdownBody(
                                  data: log.description,
                                  styleSheet: MarkdownStyleSheet(
                                    p: const TextStyle(fontSize: 13),
                                  ),
                                ),

                                const SizedBox(height: 12),

                                /// FOOTER (STATUS + TIME)
                                Row(
                                  children: [
                                    Icon(
                                      log.isPublic ? Icons.public : Icons.lock,
                                      size: 16,
                                      color: Colors.grey[700],
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      log.isPublic ? "Publik" : "Privat",
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),

                                    const Spacer(),

                                    Text(
                                      _formatTimestamp(log.date),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),

      /// =========================
      /// FLOATING ACTION BUTTONS
      /// =========================
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          /// TOMBOL VISION (KAMERA)
          FloatingActionButton(
            heroTag: "btn_vision", // Mencegah bentrok animasi
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const VisionView()),
              );
            },
            backgroundColor: Colors.blueGrey,
            foregroundColor: Colors.white,
            tooltip: "Buka Pemindai Kerusakan Jalan",
            child: const Icon(Icons.camera_alt),
          ),
          
          const SizedBox(height: 16), // Jarak antar tombol
          
          /// TOMBOL TAMBAH CATATAN (EDITOR)
          FloatingActionButton(
            heroTag: "btn_add_log", // Mencegah bentrok animasi
            onPressed: () => _goToEditor(),
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            tooltip: "Buat Catatan Baru",
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
