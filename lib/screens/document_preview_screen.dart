import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../viewmodels/document_viewmodel.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../config/theme.dart';

/// Screen for previewing and printing documents
class DocumentPreviewScreen extends StatefulWidget {
  final String memberId;
  final String documentId;

  const DocumentPreviewScreen({
    super.key,
    required this.memberId,
    required this.documentId,
  });

  @override
  State<DocumentPreviewScreen> createState() => _DocumentPreviewScreenState();
}

class _DocumentPreviewScreenState extends State<DocumentPreviewScreen> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Defer loading to after first frame to avoid notify during build
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDocument());
  }

  Future<void> _loadDocument() async {
    final viewModel = context.read<DocumentViewModel>();
    final documents = viewModel.getDocumentsForMember(widget.memberId);
    final document = documents.firstWhere((d) => d.id == widget.documentId);

    await viewModel.downloadDocument(
      memberId: widget.memberId,
      document: document,
    );

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _printDocument(Uint8List imageBytes) async {
    final pdf = pw.Document();
    
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Center(
            child: pw.Image(pw.MemoryImage(imageBytes)),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  Future<void> _shareDocument(Uint8List imageBytes, String filename) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$filename');
      await file.writeAsBytes(imageBytes);
      
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Shared from Wallet app',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final documentViewModel = context.watch<DocumentViewModel>();
    final dashboardViewModel = context.read<DashboardViewModel>();
    
    final documents = documentViewModel.getDocumentsForMember(widget.memberId);
    final document = documents.firstWhere(
      (d) => d.id == widget.documentId,
      orElse: () => documents.first,
    );
    
    final member = dashboardViewModel.getFamilyMemberById(widget.memberId);
    final imageData = documentViewModel.getDownloadedDocument(widget.documentId);
    final error = documentViewModel.error;

    return Scaffold(
      appBar: AppBar(
        title: Text(document.displayType),
        actions: [
          if (imageData != null)
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () => _shareDocument(imageData, document.filename),
            ),
          if (imageData != null)
            IconButton(
              icon: const Icon(Icons.print),
              onPressed: () => _handlePrint(imageData, document.filename),
            ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _showDeleteDialog(documentViewModel, document),
          ),
        ],
      ),
    body: _isLoading
      ? const Center(child: CircularProgressIndicator())
      : (imageData == null)
        ? _MissingFileView(
          error: error,
          onRelink: () => _relinkFile(context, documentViewModel, document),
          onDelete: () => _showDeleteDialog(documentViewModel, document),
        )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Document Info Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.15),
                                child: Builder(builder: (context) {
                                  final hasLocalPhoto = member?.photoPath != null &&
                                      (member!.photoPath!.isNotEmpty) &&
                                      File(member.photoPath!).existsSync();
                                  return ClipOval(
                                    child: hasLocalPhoto
                                        ? Image.file(
                                            File(member.photoPath!),
                                            width: 44,
                                            height: 44,
                                            fit: BoxFit.cover,
                                          )
                                        : Text(
                                            (member?.name.isNotEmpty ?? false)
                                                ? member!.name[0].toUpperCase()
                                                : '?',
                                            style: const TextStyle(fontSize: 18),
                                          ),
                                  );
                                }),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      member?.name ?? 'Unknown',
                                      style: Theme.of(context).textTheme.titleLarge,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (member != null)
                                      Text(
                                        member.relationship,
                                        style: Theme.of(context).textTheme.bodyMedium,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Backup state chip (shows when a cloud backup exists)
                          if (document.backupPath != null && document.backupPath!.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              children: const [
                                Chip(
                                  label: Text('Backed up', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  avatar: Icon(Icons.cloud_done, size: 16),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          Text('Type: ${document.displayType}'),
                          Text('Uploaded: ${document.uploadedAt.toLocal()}'
                              .split('.')[0]),
                          if (document.expiresAt != null)
                            Text(
                              'Expires: ${document.expiresAt!.toLocal()}'
                                  .split('.')[0],
                              style: TextStyle(
                                color: document.isExpired
                                    ? AppTheme.errorColor
                                    : document.isExpiringSoon
                                        ? AppTheme.warningColor
                                        : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Document Preview (Image or PDF)
                  _buildPreview(imageData, document.filename),
                  const SizedBox(height: 16),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _handlePrint(imageData, document.filename),
                          icon: const Icon(Icons.print),
                          label: const Text('Print'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _shareDocument(imageData, document.filename),
                          icon: const Icon(Icons.share),
                          label: const Text('Share'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _showDeleteDialog(
      DocumentViewModel viewModel, document) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Document'),
        content: const Text(
            'Are you sure you want to delete this document?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      final success = await viewModel.deleteDocument(
        memberId: widget.memberId,
        document: document,
      );
      if (success && mounted) {
        Navigator.pop(context);
      }
    }
  }

  Future<void> _relinkFile(BuildContext context, DocumentViewModel viewModel, dynamic document) async {
    // Prefer a generic file picker (PDF, images, etc.). If it fails, fall back to ImagePicker.
    String? newPath;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      newPath = result?.files.single.path;
    } catch (_) {}
    if (newPath == null) {
      try {
        final picker = ImagePicker();
        final picked = await picker.pickImage(source: ImageSource.gallery);
        newPath = picked?.path;
      } catch (_) {}
    }
    if (newPath == null) return;

    final ok = await viewModel.relinkDocument(
      memberId: widget.memberId,
      document: document,
      newFilePath: newPath,
    );

    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document relinked successfully')),
      );
      setState(() {});
    } else {
      final msg = viewModel.error ?? 'Failed to relink document';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }
  
  // Detect if decrypted bytes are a PDF
  bool _isPdf(Uint8List bytes, String filename) {
    if (filename.toLowerCase().endsWith('.pdf')) return true;
    if (bytes.length >= 4) {
      final header = String.fromCharCodes(bytes.sublist(0, 4));
      if (header == '%PDF') return true;
    }
    return false;
  }

  Widget _buildPreview(Uint8List bytes, String filename) {
    final isPdf = _isPdf(bytes, filename);
    if (!isPdf) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(bytes, fit: BoxFit.contain),
      );
    }
    // Render actual PDF content using PdfPreview
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (MediaQuery.of(context).size.height * 0.6).clamp(300.0, 800.0);
        return SizedBox(
          height: height,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: PdfPreview(
              build: (format) async => bytes,
              allowPrinting: false,
              allowSharing: false,
              canDebug: false,
              canChangeOrientation: false,
              canChangePageFormat: false,
              pdfFileName: filename,
            ),
          ),
        );
      },
    );
  }

  Future<void> _handlePrint(Uint8List bytes, String filename) async {
    if (_isPdf(bytes, filename)) {
      // Print the decrypted PDF as-is
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } else {
      // Treat bytes as an image and embed into a PDF for printing
      await _printDocument(bytes);
    }
  }
}

  

class _MissingFileView extends StatelessWidget {
  final String? error;
  final VoidCallback onRelink;
  final VoidCallback onDelete;

  const _MissingFileView({
    required this.error,
    required this.onRelink,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.insert_drive_file_outlined, size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            'File not found on this device',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'This can happen after uninstalling the app. You can relink the document to a file on your device or delete the entry.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.errorColor), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onRelink,
                  icon: const Icon(Icons.link),
                  label: const Text('Relink file'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }
}
