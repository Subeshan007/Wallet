import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/local_storage_service.dart';
import 'services/encryption_service.dart';
import 'services/notification_service.dart';
import 'services/cloud_backup_service.dart';
import 'repositories/user_repository.dart';
import 'repositories/document_repository.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/dashboard_viewmodel.dart';
import 'viewmodels/document_viewmodel.dart';
import 'viewmodels/theme_viewmodel.dart';
import 'config/router.dart';
import 'config/theme.dart';

/// Global notification plugin instance
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // Initialize Firebase with options
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Avoid "X-Firebase-Locale is null" warnings by setting an explicit language.
    // This is optional and does not affect authentication behavior.
    try { await FirebaseAuth.instance.setLanguageCode('en'); } catch (_) {}
    
    // Initialize notifications
    await NotificationService.initialize(flutterLocalNotificationsPlugin);
    
    runApp(const WalletApp());
  } catch (e) {
    print('Error initializing app: $e');
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text('Error initializing app: $e'),
        ),
      ),
    ));
  }
}

/// Root application widget
class WalletApp extends StatelessWidget {
  const WalletApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Initialize services
    final authService = AuthService();
    final firestoreService = FirestoreService();
    final storageService = LocalStorageService();
    final cloudBackupService = CloudBackupService(authService: authService);
    final encryptionService = EncryptionService(cloudBackupService: cloudBackupService);
    final notificationService = NotificationService(flutterLocalNotificationsPlugin);
    
    // Initialize repositories
    final userRepository = UserRepository(
      firestoreService: firestoreService,
      authService: authService,
    );
    final documentRepository = DocumentRepository(
      firestoreService: firestoreService,
      storageService: storageService,
      encryptionService: encryptionService,
      cloudBackupService: cloudBackupService,
    );
    
    return MultiProvider(
      providers: [
        // Services
        Provider<AuthService>.value(value: authService),
        Provider<FirestoreService>.value(value: firestoreService),
        Provider<LocalStorageService>.value(value: storageService),
    Provider<EncryptionService>.value(value: encryptionService),
        Provider<NotificationService>.value(value: notificationService),
    Provider<CloudBackupService>.value(value: cloudBackupService),
        
        // Repositories
        Provider<UserRepository>.value(value: userRepository),
        Provider<DocumentRepository>.value(value: documentRepository),
        
        // ViewModels
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(
            authService: authService,
            userRepository: userRepository,
            encryptionService: encryptionService,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeViewModel(),
        ),
        ChangeNotifierProxyProvider<AuthViewModel, DashboardViewModel>(
          create: (_) => DashboardViewModel(
            userRepository: userRepository,
            userId: '',
          ),
          update: (_, auth, previous) => DashboardViewModel(
            userRepository: userRepository,
            userId: auth.currentUser?.uid ?? '',
          ),
        ),
        ChangeNotifierProxyProvider<AuthViewModel, DocumentViewModel>(
          create: (_) => DocumentViewModel(
            documentRepository: documentRepository,
            notificationService: notificationService,
            userId: '',
          ),
          update: (_, auth, previous) => DocumentViewModel(
            documentRepository: documentRepository,
            notificationService: notificationService,
            userId: auth.currentUser?.uid ?? '',
          ),
        ),
      ],
      child: Consumer<AuthViewModel>(
        builder: (context, authViewModel, _) {
          final themeVM = context.watch<ThemeViewModel>();
          return MaterialApp.router(
            title: 'Wallet',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            // Theme controlled by settings
            themeMode: themeVM.themeMode,
            routerConfig: createRouter(authViewModel),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
}
