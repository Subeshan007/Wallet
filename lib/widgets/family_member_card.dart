import 'package:flutter/material.dart';
import 'dart:io';
import '../models/family_member_model.dart';
import '../config/theme.dart';

/// Card widget for displaying family member information
class FamilyMemberCard extends StatelessWidget {
  final FamilyMemberModel member;
  final VoidCallback onTap;

  const FamilyMemberCard({
    super.key,
    required this.member,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = AppTheme.primaryColor;
    final hasLocalPhoto = member.photoPath != null &&
        member.photoPath!.isNotEmpty &&
        File(member.photoPath!).existsSync();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Stack(
        children: [
          // Left accent stripe
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 4, decoration: BoxDecoration(color: accent, borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              onTap: onTap,
              leading: Hero(
                tag: 'member-avatar-${member.id}',
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: hasLocalPhoto ? Colors.transparent : accent,
                  foregroundColor: Colors.white,
                  child: hasLocalPhoto
                      ? ClipOval(
                          child: Image.file(
                            File(member.photoPath!),
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Text(
                              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                        )
                      : Text(
                          member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
              title: Text(
                member.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Wrap(
                spacing: 6,
                runSpacing: -6,
                children: [
                  Builder(builder: (context) {
                    final dark = Theme.of(context).brightness == Brightness.dark;
                    final bg = dark ? const Color(0xFF2C2F33) : AppTheme.chipBg;
                    final border = dark ? const Color(0xFF3A3D42) : AppTheme.borderColor;
                    final label = dark ? Colors.white : AppTheme.chipText;
                    return Chip(
                      label: Text(member.relationship, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: label)),
                      backgroundColor: bg,
                      side: BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }),
                ],
              ),
              trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
          ),
        ],
      ),
    );
  }
}
