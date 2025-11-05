import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../config/theme.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/theme_viewmodel.dart';
import '../viewmodels/document_viewmodel.dart';
import '../services/cloud_backup_service.dart';
import '../services/encryption_service.dart';

/// Settings screen with logout and account management
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final themeVM = context.watch<ThemeViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          // Account Section
          const _SectionHeader(title: 'Account'),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            subtitle: Text(authViewModel.currentUser?.displayName ?? 'User'),
          ),
          ListTile(
            leading: const Icon(Icons.email),
            title: const Text('Email'),
            subtitle: Text(authViewModel.currentUser?.email ?? ''),
          ),
          const Divider(),

          // Appearance Section
          const _SectionHeader(title: 'Appearance'),
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode),
            title: const Text('Dark mode'),
            subtitle: Text(themeVM.isDark ? 'Enabled' : 'Disabled'),
            value: themeVM.isDark,
            onChanged: (val) => themeVM.setDark(val),
          ),
          ListTile(
            leading: const Icon(Icons.brightness_auto),
            title: const Text('Use system theme'),
      trailing: themeVM.themeMode == ThemeMode.system
        ? const Icon(Icons.check, color: AppTheme.primaryColor)
        : null,
            onTap: () => themeVM.setThemeMode(ThemeMode.system),
          ),
          const Divider(),

          // Security Section
          const _SectionHeader(title: 'Security & Privacy'),
          ListTile(
            leading: const Icon(Icons.lock),
            title: const Text('Encryption'),
            subtitle: const Text('All documents are encrypted with AES-256'),
            trailing: const Icon(Icons.check_circle, color: AppTheme.primaryColor),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vpn_key),
            title: const Text('Cloud-protected key (auto-restore)'),
            subtitle: const Text('Store your encryption key in your Google Drive App Data to restore across reinstalls'),
            value: themeVM.cloudProtectedKeyEnabled,
            onChanged: (val) async {
              await themeVM.setCloudProtectedKeyEnabled(val);
              // Best-effort: prompt Drive scope and sync key when enabling
              if (val) {
                try {
                  final authVM = context.read<AuthViewModel>();
                  final cloud = context.read<CloudBackupService>();
                  final enc = context.read<EncryptionService>();
                  await cloud.authService.ensureDriveAppDataScope();
                  // Re-initialize to trigger upload
                  final uid = authVM.currentUser?.uid;
                  if (uid != null) {
                    await enc.initializeKey(uid);
                  }
                } catch (_) {}
              }
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.cloud_upload),
            title: const Text('Enable secure cloud backup'),
            subtitle: const Text('Keep an encrypted copy in the cloud for auto-restore after reinstall'),
            value: themeVM.cloudBackupEnabled,
            onChanged: (val) => themeVM.setCloudBackupEnabled(val),
          ),
          if (themeVM.cloudBackupEnabled)
            ListTile(
              leading: const Icon(Icons.backup),
              title: const Text('Back up all documents now'),
              subtitle: const Text('Uploads encrypted copies for documents that don\'t have a backup yet'),
              onTap: () async {
                final docVM = context.read<DocumentViewModel>();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Starting backup...')),
                );
                // First, try ensuring Drive AppData access for smoother backup
                try {
                  await context.read<DocumentViewModel>().documentRepository.ensureDriveBackupAccess();
                } catch (_) {}
                final result = await docVM.backupAllExistingDocuments();
                if (!context.mounted) return;
                final skipped = result['skippedMissing'] ?? 0;
                final base = 'Backup complete: ${result['backedUp']} of ${result['attempted']} documents backed up';
                final errors = (result['errors'] ?? 0) as int;
                final lastError = (result['lastError'] ?? '') as String;
                if (skipped > 0) {
                  // Offer to relink the missing documents right now
                  final proceed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Some documents are missing locally'),
                      content: Text(
                          'We skipped $skipped document(s) because their encrypted files are not on this device.\n\n'
                          'Would you like to relink them now from your gallery to create a secure backup?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Not now'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Relink now'),
                        ),
                      ],
                    ),
                  );

                  if (proceed == true && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Relinking missing documents...')),
                    );
                    final relinkResult = await docVM.relinkMissingDocumentsWithPicker();
                    if (!context.mounted) return;
                    final relinked = relinkResult['relinkedBackedUp'] ?? 0;
                    final canceled = relinkResult['canceled'] ?? 0;
                    final errors = relinkResult['errors'] ?? 0;
                    final msg = 'Relinked and backed up $relinked item(s).'
                        '${canceled > 0 ? ' Canceled: $canceled.' : ''}'
                        '${errors > 0 ? ' Errors: $errors.' : ''}';
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$base (skipped $skipped missing files)')));
                  }
                } else {
                  // If nothing was backed up but attempts were made, offer to grant Drive access and retry
                  if ((result['attempted'] ?? 0) > 0 && (result['backedUp'] ?? 0) == 0) {
                    final retry = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Allow Drive backup access?'),
                        content: Text(
                            'We couldn\'t complete the backup.\n\n${errors > 0 && lastError.isNotEmpty ? 'Reason: $lastError\n\n' : ''}'
                            'Grant Google Drive App Data access and retry?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Grant & Retry')),
                        ],
                      ),
                    );
                    if (retry == true && context.mounted) {
                      // Request scope and retry once
                      await context.read<DocumentViewModel>().documentRepository.ensureDriveBackupAccess();
                      final result2 = await docVM.backupAllExistingDocuments();
                      if (!context.mounted) return;
                      final errors2 = (result2['errors'] ?? 0) as int;
                      final lastError2 = (result2['lastError'] ?? '') as String;
                      final base2 = 'Backup complete: ${result2['backedUp']} of ${result2['attempted']} documents backed up';
                      if ((result2['attempted'] ?? 0) > 0 && (result2['backedUp'] ?? 0) == 0 && errors2 > 0) {
                        // Still failed; show guidance
                        await showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Backup to Drive failed'),
                            content: Text(
                                'Reason: $lastError2\n\n'
                                'How to fix:\n'
                                '• Ensure you accepted the Google Drive access prompt.\n'
                                '• Use a Google account that is whitelisted as a Test user in the OAuth consent screen.\n'
                                '• Ensure the Google Drive API is enabled for your Firebase/Cloud project.\n\n'
                                'You can also try again later from Settings.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                            ],
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(base2)));
                      }
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(base)));
                    }
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(base)));
                  }
                }
              },
            ),
          ListTile(
            leading: const Icon(Icons.privacy_tip),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => _showPrivacyPolicy(context),
          ),
          ListTile(
            leading: const Icon(Icons.description),
            title: const Text('Terms of Service'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => _showTermsOfService(context),
          ),
          const Divider(),

          // Actions Section
          const _SectionHeader(title: 'Actions'),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Logout'),
            onTap: () => _showLogoutDialog(context, authViewModel),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: const Text('Delete Account',
                style: TextStyle(color: Colors.red)),
            onTap: () => _showDeleteAccountDialog(context, authViewModel),
          ),
          const Divider(),

          // App Info
          const _SectionHeader(title: 'About'),
          const ListTile(
            leading: Icon(Icons.person),
            title: Text('Creator'),
            subtitle: Text('Subeshan'),
          ),
          const ListTile(
            leading: Icon(Icons.info),
            title: Text('Version'),
            subtitle: Text('1.0.0'),
          ),
          const ListTile(
            leading: Icon(Icons.copyright),
            title: Text('© 2025 Wallet App'),
            subtitle: Text('Secure Family Document Management'),
          ),
        ],
      ),
    );
  }
  
  // Colored section header widget (helper class is defined below SettingsScreen)

  Future<void> _showLogoutDialog(
      BuildContext context, AuthViewModel viewModel) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      await viewModel.signOut();
    }
  }

  Future<void> _showDeleteAccountDialog(
      BuildContext context, AuthViewModel viewModel) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
            'Are you sure you want to delete your account? This action cannot be undone and all your data will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      final success = await viewModel.deleteAccount();
      if (!success && viewModel.error != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(viewModel.error!)),
        );
      } else if (success && context.mounted) {
        // Ensure we land on the sign-in screen and clear back stack
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(); // Close the dialog if still open
        }
        // Navigate to sign-in; GoRouter will keep us there because forceSignIn is set
        if (context.mounted) {
          // Use go_router if available via extension
          try {
            // ignore: use_build_context_synchronously
            context.go('/signin');
          } catch (_) {
            // Fallback for plain Navigator apps
            // ignore: use_build_context_synchronously
            Navigator.of(context).pushNamedAndRemoveUntil('/signin', (route) => false);
          }
        }
      }
    }
  }

  void _showPrivacyPolicy(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            'Privacy Policy\n\n'
            '1. Data Collection\n'
            'We collect only the information necessary to provide our services, including your Google account information and uploaded documents.\n\n'
            '2. Data Storage\n'
            'All documents are encrypted using AES-256 encryption. If "Secure cloud backup" is enabled, an encrypted copy is stored in your Google Drive App Data folder for restore. '
            'If "Cloud-protected key" is enabled (default), your encryption key is securely stored in your Google Drive App Data to allow automatic restore across reinstalls. You can disable this at any time in Settings.\n\n'
            '3. Data Usage\n'
            'Your data is used solely for the purpose of document management and backup/restore and is never sold or shared with third parties.\n\n'
            '4. Data Security\n'
            'We use industry-standard security measures including HTTPS, encryption, and secure authentication.\n\n'
            '5. User Rights\n'
            'You have the right to access, modify, or delete your data at any time through the app.\n\n'
            'For more information, contact us at support@walletapp.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showTermsOfService(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terms of Service'),
        content: const SingleChildScrollView(
          child: Text(
            'Terms of Service\n\n'
            '1. Acceptance of Terms\n'
            'By using this app, you agree to these terms of service.\n\n'
            '2. User Responsibilities\n'
            'You are responsible for maintaining the confidentiality of your account and for all activities under your account.\n\n'
            '3. Prohibited Use\n'
            'You may not use this app for any illegal or unauthorized purpose.\n\n'
            '4. Backup and Restore\n'
            'If enabled, Wallet stores an encrypted copy of your documents in your Google Drive App Data folder. If "Cloud-protected key" is enabled (default), your encryption key is also stored in your Google Drive App Data to enable automatic restore across reinstalls. You can disable either of these options at any time in Settings.\n\n'
            '5. Service Availability\n'
            'We strive to provide reliable service but do not guarantee uninterrupted availability.\n\n'
            '6. Limitation of Liability\n'
            'We are not liable for any damages arising from the use of this app.\n\n'
            '7. Changes to Terms\n'
            'We reserve the right to modify these terms at any time.\n\n'
            'For questions, contact us at support@walletapp.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.85),
        ),
      ),
    );
  }
}
