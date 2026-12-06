import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'core/constants/app_theme.dart';
import 'services/app_update_service.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/profile_share_service.dart';
import 'screens/login_screen.dart';
import 'screens/client_directory_screen.dart';
import 'widgets/share_profile_modal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Khởi tạo Firebase theo cấu hình nền tảng
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Kích hoạt Firestore Offline-First Persistence theo mục 8.3 SRS
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (e) {
    print('Firebase initialization notice: $e');
  }

  runApp(const FitApp());
}

class FitApp extends StatelessWidget {
  const FitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>(create: (_) => AuthService()),
        Provider<FirestoreService>(create: (_) => FirestoreService()),
      ],
      child: MaterialApp(
        title: 'FITAPP Trainer Engine',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _pendingShareCode;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      AppUpdateService.startWebAutoUpdateListener();
    }
    _pendingShareCode = ProfileShareService.extractShareCode(
      Uri.base.queryParameters['share'] ?? '',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_pendingShareCode != null) {
      return SharedProfileLoaderScreen(
        shareCode: _pendingShareCode!,
        onExitToApp: () {
          setState(() => _pendingShareCode = null);
        },
      );
    }

    final authService = Provider.of<AuthService>(context);

    if (authService.isAuthenticated) {
      return const ClientDirectoryScreen();
    }

    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          return const ClientDirectoryScreen();
        }

        return const LoginScreen();
      },
    );
  }
}
