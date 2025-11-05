import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../viewmodels/document_viewmodel.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../models/document_model.dart';
import '../config/theme.dart';

/// Screen for adding a new document
class AddDocumentScreen extends StatefulWidget {
  final String memberId;

  const AddDocumentScreen({
    super.key,
    required this.memberId,
  });

  @override
  State<AddDocumentScreen> createState() => _AddDocumentScreenState();
}

class _AddDocumentScreenState extends State<AddDocumentScreen> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  
  XFile? _selectedImage;
  String? _selectedPdfPath;
  String? _selectedPdfName;
  DocumentType _selectedType = DocumentType.aadhaarCard;
  final _customTypeController = TextEditingController();
  DateTime? _expiryDate;

  @override
  void dispose() {
    _customTypeController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  Future<void> _pickPdf() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: false,
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.single;
        setState(() {
          _selectedPdfPath = file.path;
          _selectedPdfName = file.name;
          _selectedImage = null; // ensure only one selection active
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick PDF: $e')),
      );
    }
  }

  Future<void> _uploadDocument() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImage == null && _selectedPdfPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an image or PDF')),
      );
      return;
    }

    final viewModel = context.read<DocumentViewModel>();
    bool success = false;

    if (_selectedImage != null) {
      success = await viewModel.uploadDocument(
        memberId: widget.memberId,
        imageFile: _selectedImage!,
        type: _selectedType,
        customType: _selectedType == DocumentType.other
            ? _customTypeController.text
            : null,
        expiresAt: _expiryDate,
      );
    } else if (_selectedPdfPath != null) {
      success = await viewModel.uploadDocumentFromPath(
        memberId: widget.memberId,
        filePath: _selectedPdfPath!,
        type: _selectedType,
        customType: _selectedType == DocumentType.other
            ? _customTypeController.text
            : null,
        expiresAt: _expiryDate,
      );
    }

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document uploaded successfully')),
      );
      context.pop();
    } else if (viewModel.error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(viewModel.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DocumentViewModel>();
    final dashboard = context.watch<DashboardViewModel>();
    final member = dashboard.getFamilyMemberById(widget.memberId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Document'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (member != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.15),
                    child: Builder(builder: (context) {
                      final hasLocalPhoto = member.photoPath != null &&
                          member.photoPath!.isNotEmpty &&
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
                                member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                                style: const TextStyle(fontSize: 18),
                              ),
                      );
                    }),
                  ),
                  title: Text(member.name, style: Theme.of(context).textTheme.titleMedium),
                  subtitle: Text(member.relationship),
                ),
              if (member != null) const SizedBox(height: 8),
              // Image/PDF Preview or Picker
              if (_selectedImage != null)
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_selectedImage!.path),
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => setState(() => _selectedImage = null),
                    ),
                  ],
                )
              else if (_selectedPdfPath != null)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: Container(
                    key: const ValueKey('pdf-box'),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF1E2023)
                        : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF2C2F33)
                          : Colors.grey[300]!,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: const Icon(Icons.picture_as_pdf, color: AppTheme.accentColor, size: 32),
                    title: Text(
                      _selectedPdfName ?? 'Selected PDF',
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      _selectedPdfPath!,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() { _selectedPdfPath = null; _selectedPdfName = null; }),
                      tooltip: 'Remove',
                    ),
                  ),
                  ),
                )
              else
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: Container(
                    key: const ValueKey('empty-upload'),
                  height: 200,
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF1E2023)
                        : Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate,
                        size: 64,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _pickImage(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('Camera'),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => _pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library),
                              label: const Text('Gallery'),
                            ),
                            ElevatedButton.icon(
                              onPressed: _pickPdf,
                              icon: const Icon(Icons.picture_as_pdf),
                              label: const Text('PDF'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
              const SizedBox(height: 24),

              // Document Type
              DropdownButtonFormField<DocumentType>(
                initialValue: _selectedType,
                decoration: const InputDecoration(
                  labelText: 'Document Type',
                  prefixIcon: Icon(Icons.description),
                ),
                items: DocumentType.values
                    .map((type) => DropdownMenuItem(
                          value: type,
                          child: Text(type.displayName),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedType = value);
                  }
                },
              ),
              const SizedBox(height: 16),

              // Custom Type (if Other is selected)
              if (_selectedType == DocumentType.other)
                TextFormField(
                  controller: _customTypeController,
                  decoration: const InputDecoration(
                    labelText: 'Custom Type',
                    hintText: 'Enter document type',
                  ),
                  validator: (value) {
                    if (_selectedType == DocumentType.other &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Please enter a custom type';
                    }
                    return null;
                  },
                ),
              if (_selectedType == DocumentType.other)
                const SizedBox(height: 16),

              // Expiry Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today),
                title: Text(_expiryDate == null
                    ? 'Set Expiry Date (Optional)'
                    : 'Expires: ${_expiryDate!.toLocal()}'.split(' ')[0]),
                trailing: _expiryDate != null
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _expiryDate = null),
                      )
                    : null,
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _expiryDate ?? DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                  );
                  if (date != null) {
                    setState(() => _expiryDate = date);
                  }
                },
              ),
              const SizedBox(height: 32),

              // Upload Button
              ElevatedButton(
                onPressed: viewModel.isLoading ? null : _uploadDocument,
                child: viewModel.isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Upload Document'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
