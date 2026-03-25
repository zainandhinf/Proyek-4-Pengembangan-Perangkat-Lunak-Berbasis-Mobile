/// Halaman untuk membuat dan mengedit log (Catatan LogBook)
///
/// Fitur utama:
/// 1. Input judul, deskripsi (Markdown), kategori teknis
/// 2. Toggle privasi (Public / Private)
/// 3. Preview Markdown secara real-time
/// 4. Mendukung mode tambah dan edit
///
/// Prinsip:
/// - UI hanya mengirim data ke Controller
/// - Tidak mengandung logic bisnis

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:logbook_app_031/features/logbook/log_controller.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';

class LogEditorPage extends StatefulWidget {
  /// Jika null → mode tambah
  /// Jika ada → mode edit
  final LogModel? log;

  /// Index digunakan saat update data
  final int? index;

  /// Controller untuk akses logic bisnis
  final LogController controller;

  /// Data user aktif (untuk authorId & teamId)
  final Map<String, dynamic> currentUser;

  const LogEditorPage({
    super.key,
    this.log,
    this.index,
    required this.controller,
    required this.currentUser,
  });

  @override
  State<LogEditorPage> createState() => _LogEditorPageState();
}

class _LogEditorPageState extends State<LogEditorPage> {
  bool _isPublic = false;

  late TextEditingController _titleController;
  late TextEditingController _descController;

  String _selectedCategory = "Software";

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(text: widget.log?.title ?? "");

    _descController = TextEditingController(
      text: widget.log?.description ?? "",
    );

    _selectedCategory = widget.log?.category ?? "Software";

    _isPublic = widget.log?.isPublic ?? false;

    // supaya preview langsung update ketika mengetik
    _descController.addListener(() {
      setState(() {});
    });
  }

  /// Menyimpan data log
  ///
  /// - Jika log == null → tambah baru
  /// - Jika tidak → update log
  void _save() {
    if (widget.log == null) {
      // Tambah log baru
      widget.controller.addLog(
        _titleController.text,
        _descController.text,
        _selectedCategory,
        widget.currentUser['uid'],
        widget.currentUser['teamId'],
        _isPublic,
      );
    } else {
      // Update log
      widget.controller.updateLog(
        widget.index!,
        _titleController.text,
        _descController.text,
        _selectedCategory,
        _isPublic,
      );
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Catatan berhasil disimpan")));

    Navigator.pop(context);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.log == null ? "Catatan Baru" : "Edit Catatan"),
          bottom: const TabBar(
            tabs: [
              Tab(text: "Editor"),
              Tab(text: "Pratinjau"),
            ],
          ),
          actions: [IconButton(icon: const Icon(Icons.save), onPressed: _save)],
        ),

        body: TabBarView(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: "Judul",
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedCategory,
                    decoration: const InputDecoration(
                      labelText: "Kategori Teknis",
                    ),
                    items: ["Mechanical", "Electronic", "Software"].map((cat) {
                      return DropdownMenuItem(value: cat, child: Text(cat));
                    }).toList(),
                    onChanged: (val) =>
                        setState(() => _selectedCategory = val!),
                  ),

                  const SizedBox(height: 12),

                  SwitchListTile(
                    title: const Text("Jadikan Publik"),
                    subtitle: Text(
                      _isPublic
                          ? "Anggota tim lain dapat melihat catatan ini"
                          : "Hanya Anda yang dapat melihat catatan ini",
                    ),
                    value: _isPublic,
                    onChanged: (bool value) {
                      setState(() {
                        _isPublic = value;
                      });
                    },
                    secondary: Icon(
                      _isPublic ? Icons.public : Icons.lock_outline,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Expanded(
                    child: TextField(
                      controller: _descController,
                      maxLines: null,
                      expands: true,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        hintText: "Tulis catatan dengan Markdown...",
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Markdown(
                data: _descController.text.isEmpty
                    ? "Belum ada isi catatan..."
                    : _descController.text,
              ),
            ),
          ],
        ),

        floatingActionButton: FloatingActionButton(
          onPressed: _save,
          child: const Icon(Icons.save),
        ),
      ),
    );
  }
}
