import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/databaseService.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Use IndexedDB-backed sqflite on web, and FFI on desktop
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // after DB is initialized
  final db = await DatabaseHelper.instance.database;
  debugPrint('SQLite DB path: ${db.path}');

  runApp(const MaterialApp(
    home: ImageUploadScreen(),
    debugShowCheckedModeBanner: false,
  ));
}
// ---------------- Image Upload Screen ----------------
class ImageUploadScreen extends StatefulWidget {
  const ImageUploadScreen({super.key});
  @override
  State<ImageUploadScreen> createState() => _ImageUploadScreenState();
}

class _ImageUploadScreenState extends State<ImageUploadScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;

  Future<void> _pickImage() async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    setState(() {
      _imageBytes = bytes;
    });
  }

  Future<void> _saveData() async {
    final msg = _messageController.text.trim();
    if (msg.isEmpty || _imageBytes == null) return;

    await DatabaseHelper.instance.insertMessage(message: msg, image: _imageBytes!);

    setState(() {
      _messageController.clear();
      _imageBytes = null;
    });
  }

  Future<List<Map<String, dynamic>>> _fetchData() {
    return DatabaseHelper.instance.fetchMessages();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Image Upload & Fetch (SQLite)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: () async {
              final rows = await DatabaseHelper.instance.fetchMessages();
              debugPrint('Rows: ${rows.length}');
              for (final r in rows.take(3)) {
                final img = r['image'] as Uint8List?;
                debugPrint('id=${r['id']} msg=${r['message']} imageBytes=${img?.length}');
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Logged ${rows.length} rows to console')),
                );
              }
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                labelText: 'Enter your message',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.image),
              label: const Text('Pick Image'),
            ),
            if (_imageBytes != null) ...[
              const SizedBox(height: 10),
              Image.memory(_imageBytes!, height: 150),
            ],
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _saveData,
              child: const Text('Save to SQLite'),
            ),
            const Divider(height: 30),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _fetchData(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data!;
                  if (data.isEmpty) {
                    return const Center(child: Text('No data found.'));
                  }
                  return ListView.builder(
                    itemCount: data.length,
                    itemBuilder: (context, index) {
                      final item = data[index];
                      final msg = (item['message'] ?? '') as String;
                      final bytes = item['image'] as Uint8List?;
                      return Card(
                        child: ListTile(
                          title: Text(msg),
                          subtitle: bytes != null
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Image.memory(bytes, height: 100),
                                )
                              : null,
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
    );
  }
}
