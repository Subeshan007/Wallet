import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/document_model.dart';
import '../config/theme.dart';

/// Card widget for displaying document information
class DocumentCard extends StatelessWidget {
  final DocumentModel document;
  final VoidCallback onTap;

  const DocumentCard({
    super.key,
    required this.document,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
  final statusColor = _getStatusColor();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Stack(
        children: [
          // Left status accent
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 4, decoration: BoxDecoration(color: statusColor, borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              onTap: onTap,
              leading: CircleAvatar(
                backgroundColor: statusColor,
                child: Icon(_getDocumentIcon(), color: Colors.white),
              ),
              title: Text(
                document.displayType,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _buildChips(context),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Uploaded: ${DateFormat('MMM dd, yyyy').format(document.uploadedAt)}',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                  if (document.expiresAt != null)
                    Text(
                      'Expires: ${DateFormat('MMM dd, yyyy').format(document.expiresAt!)}',
                      style: TextStyle(
                        color: document.isExpired
                            ? AppTheme.errorColor
                            : document.isExpiringSoon
                                ? AppTheme.warningColor
                                : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        fontWeight: document.isExpired || document.isExpiringSoon
                            ? FontWeight.bold
                            : null,
                      ),
                    ),
                ],
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (document.encrypted)
                    Icon(Icons.lock, size: 16, color: AppTheme.successColor),
                  const SizedBox(height: 4),
                  Icon(Icons.arrow_forward_ios, size: 16, color: statusColor),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getDocumentIcon() {
    switch (document.type) {
      case DocumentType.aadhaarCard:
        return Icons.badge;
      case DocumentType.birthCertificate:
        return Icons.child_care;
      case DocumentType.other:
        return Icons.description;
    }
  }

  Color _getStatusColor() {
    if (document.isExpired) {
      return AppTheme.errorColor;
    } else if (document.isExpiringSoon) {
      return AppTheme.warningColor;
    }
    return AppTheme.primaryColor;
  }

  List<Widget> _buildChips(BuildContext context) {
    final List<Widget> chips = [];
    final dark = Theme.of(context).brightness == Brightness.dark;
    final neutralBg = dark ? const Color(0xFF2C2F33) : AppTheme.chipBg;
    final neutralLabel = dark ? Colors.white : AppTheme.chipText;
    final neutralBorder = dark ? const Color(0xFF3A3D42) : AppTheme.borderColor;

    // Document type
    chips.add(_buildChip(
      document.displayType,
      background: neutralBg,
      labelColor: neutralLabel,
      borderColor: neutralBorder,
    ));

    // Encryption state
    if (document.encrypted) {
      chips.add(_buildChip(
        'Encrypted',
        background: dark ? AppTheme.successColor.withValues(alpha: 0.18) : AppTheme.successBg,
        labelColor: AppTheme.successColor,
        icon: Icons.lock,
        borderColor: dark ? AppTheme.successColor.withValues(alpha: 0.35) : AppTheme.successBg.withValues(alpha: 0.7),
      ));
    }

    // Expiry state
    if (document.expiresAt != null) {
      if (document.isExpired) {
        chips.add(_buildChip(
          'Expired',
          background: neutralBg,
          labelColor: AppTheme.errorColor,
          borderColor: neutralBorder,
        ));
      } else if (document.isExpiringSoon) {
        chips.add(_buildChip(
          'Expiring soon',
          background: dark ? AppTheme.warningColor.withValues(alpha: 0.18) : AppTheme.warningBg,
          labelColor: AppTheme.warningColor,
          borderColor: dark ? AppTheme.warningColor.withValues(alpha: 0.35) : AppTheme.warningBg.withValues(alpha: 0.7),
        ));
      } else {
        chips.add(_buildChip(
          'Active',
          background: neutralBg,
          labelColor: neutralLabel,
          borderColor: neutralBorder,
        ));
      }
    } else {
      chips.add(_buildChip(
        'No expiry',
        background: neutralBg,
        labelColor: neutralLabel,
        borderColor: neutralBorder,
      ));
    }

    return chips;
  }

  Widget _buildChip(String label, {required Color background, required Color labelColor, IconData? icon, Color? borderColor}) {
    return Chip(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      visualDensity: VisualDensity.compact,
      labelPadding: icon != null ? const EdgeInsets.only(right: 6) : EdgeInsets.zero,
      avatar: icon != null
          ? Icon(icon, size: 14, color: labelColor)
          : null,
      label: Text(label, style: TextStyle(color: labelColor, fontSize: 12, fontWeight: FontWeight.w600)),
      backgroundColor: background,
      side: BorderSide(color: borderColor ?? background.withValues(alpha: 0.7)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
