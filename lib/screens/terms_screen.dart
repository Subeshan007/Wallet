import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/theme_viewmodel.dart';

class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  bool _agree = false;

  @override
  Widget build(BuildContext context) {
    final themeVM = context.watch<ThemeViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Privacy'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome to Wallet', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(
                        'Please review and accept our Terms of Service and Privacy Policy to continue.'
                        '\n\nKey points:'
                        '\n• Your documents are encrypted end‑to‑end on your device.'
                        '\n• When "Secure cloud backup" is enabled (default), an encrypted copy of documents is stored in your Google Drive App Data folder so they can be restored after reinstall. '
                        'Only encrypted bytes are uploaded; your keys never leave your device.'
                        '\n• You can turn this off anytime in Settings. If disabled, new documents won\'t be backed up and may need manual relinking after reinstall.'
                        '\n\nBy continuing, you agree to the Terms and Privacy Policy below.',
                      ),
                      const SizedBox(height: 16),
                      _policySection(context),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Checkbox(
                            value: _agree,
                            onChanged: (v) => setState(() => _agree = v ?? false),
                          ),
                          const Expanded(
                            child: Text(
                              'I have read and agree to the Terms of Service and Privacy Policy.',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        value: themeVM.cloudBackupEnabled,
                        onChanged: (v) => themeVM.setCloudBackupEnabled(v),
                        title: const Text('Enable secure cloud backup (recommended)'),
                        subtitle: const Text('Encrypted copy in your Google Drive App Data folder for auto‑restore'),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _agree ? () async {
                        await context.read<AuthViewModel>().acceptTerms();
                        if (!context.mounted) return;
                        // If we're presented modally from the sign-in flow, pop with a success result
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop(true);
                        } else {
                          // Fallback: navigate to sign-in if there's no back stack
                          context.go('/signin');
                        }
                      } : null,
                      child: const Text('Accept & Continue'),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _policySection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text('Terms of Service', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text(
          'By using Wallet you agree to use the app lawfully, keep your account secure, and understand that the service is provided as‑is without guarantees. You can delete your account and data at any time.',
        ),
        SizedBox(height: 12),
        Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text(
          'We encrypt your documents on your device using strong encryption. When secure cloud backup is enabled, an encrypted copy is stored in your Google Drive App Data folder so your documents can be restored after reinstall. '
          'We never upload your encryption keys. We do not sell or share your data. You can disable backup in Settings and delete your account and data at any time.',
        ),
      ],
    );
  }
}
