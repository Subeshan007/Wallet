import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import '../viewmodels/dashboard_viewmodel.dart';
import '../viewmodels/document_viewmodel.dart';
import '../widgets/document_card.dart';
import '../services/local_storage_service.dart';
import 'package:uuid/uuid.dart';

/// Screen showing details and documents for a family member
class FamilyMemberDetailsScreen extends StatefulWidget {
  final String memberId;

  const FamilyMemberDetailsScreen({
    super.key,
    required this.memberId,
  });

  @override
  State<FamilyMemberDetailsScreen> createState() =>
      _FamilyMemberDetailsScreenState();
}

class _FamilyMemberDetailsScreenState extends State<FamilyMemberDetailsScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  @override
  void initState() {
    super.initState();
    // Load documents for this member
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DocumentViewModel>().loadDocuments(widget.memberId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dashboardViewModel = context.watch<DashboardViewModel>();
    final documentViewModel = context.watch<DocumentViewModel>();
    final member = dashboardViewModel.getFamilyMemberById(widget.memberId);

    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Family Member')),
        body: const Center(child: Text('Family member not found')),
      );
    }

  final documents = documentViewModel.getDocumentsForMember(widget.memberId);
  final filtered = _searchQuery.trim().isEmpty
    ? documents
    : documents
      .where((d) =>
        d.filename.toLowerCase().contains(_searchQuery.toLowerCase()) ||
        d.displayType.toLowerCase().contains(_searchQuery.toLowerCase()))
      .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(member.name),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: Container(height: 3, color: Theme.of(context).colorScheme.secondary),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit name',
            onPressed: () => _editNameDialog(context, dashboardViewModel, member),
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _showDeleteDialog(context, dashboardViewModel),
          ),
        ],
      ),
      body: Column(
        children: [
          // Member Info Card
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Hero(
                    tag: 'member-avatar-${member.id}',
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.15),
                      child: Builder(builder: (context) {
                      final hasLocalPhoto = member.photoPath != null &&
                          member.photoPath!.isNotEmpty &&
                          File(member.photoPath!).existsSync();
                        return ClipOval(
                          child: hasLocalPhoto
                              ? Image.file(
                                  File(member.photoPath!),
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Text(
                                    member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                                    style: const TextStyle(fontSize: 24),
                                  ),
                                )
                              : Text(
                                  member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                                  style: const TextStyle(fontSize: 24),
                                ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          member.relationship,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changePhoto(context, dashboardViewModel, member),
                    icon: const Icon(Icons.camera_alt),
                    tooltip: 'Change photo',
                  )
                ],
              ),
            ),
          ),

          // Documents Section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Container(width: 6, height: 24, decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary, borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 8),
                      Text(
                        'Documents',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ]),
                    ElevatedButton.icon(
                      onPressed: () =>
                          context.push('/add-document/${widget.memberId}'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search documents by name or type',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.clear),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Documents List
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: documentViewModel.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : documents.isEmpty
                      ? Center(
                          key: const ValueKey('empty-docs'),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                            Icon(
                              Icons.insert_drive_file_outlined,
                              size: 64,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No documents added yet',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => context
                                  .push('/add-document/${widget.memberId}'),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Document'),
                            ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          key: const ValueKey('docs-list'),
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final document = filtered[index];
                            return DocumentCard(
                              document: document,
                              onTap: () => context.push(
                                  '/document-preview/${widget.memberId}/${document.id}'),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteDialog(
      BuildContext context, DashboardViewModel viewModel) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Family Member'),
        content: const Text(
            'Are you sure you want to delete this family member and all their documents?'),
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

    if (result == true && context.mounted) {
      final success = await viewModel.deleteFamilyMember(widget.memberId);
      if (success && context.mounted) {
        context.pop();
      }
    }
  }

  Future<void> _changePhoto(BuildContext context, DashboardViewModel viewModel, member) async {
    try {
      final xfile = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (xfile == null) return;

      final storage = context.read<LocalStorageService>();
      final bytes = await File(xfile.path).readAsBytes();
      final fileName = const Uuid().v4() + '.jpg';
      final savedPath = await storage.saveAvatar(fileName: fileName, data: Uint8List.fromList(bytes));

      final updated = member.copyWith(photoPath: savedPath);
      final ok = await viewModel.updateFamilyMember(member: updated);
      if (!context.mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Photo updated')));
        setState(() {});
      } else if (viewModel.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update photo: ${viewModel.error}')));
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to change photo: $e')));
    }
  }

  Future<void> _editNameDialog(BuildContext context, DashboardViewModel viewModel, member) async {
    final controller = TextEditingController(text: member.name);
    final newName = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (newName == null) return;
    if (newName.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name cannot be empty')));
      return;
    }
    final updated = member.copyWith(name: newName);
    final ok = await viewModel.updateFamilyMember(member: updated);
    if (!context.mounted) return;
    if (!ok && viewModel.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update name: ${viewModel.error}')));
    }
    setState(() {});
  }
}
