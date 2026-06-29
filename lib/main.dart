import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:flutter/material.dart';
import 'package:vacunacion/core/constants.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/firebase_options.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/ui/auth/change_password_screen.dart';
import 'package:vacunacion/ui/auth/login_screen.dart';
import 'package:vacunacion/ui/coordinator_campaign/campaign_dashboard.dart';
import 'package:vacunacion/ui/coordinator_brigade/brigade_dashboard.dart';
import 'package:vacunacion/ui/vaccinator/vaccinator_dashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase using currentPlatform default configurations
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    print('Firebase initialization error: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campaña de Vacunación',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const AuthStateWrapper(),
    );
  }
}

class AuthStateWrapper extends StatefulWidget {
  const AuthStateWrapper({super.key});

  @override
  State<AuthStateWrapper> createState() => _AuthStateWrapperState();
}

class _AuthStateWrapperState extends State<AuthStateWrapper> {
  final FirebaseService _firebaseService = FirebaseService();
  bool _initializing = true;
  Widget _homeScreen = const LoginScreen();

  @override
  void initState() {
    super.initState();
    _checkAuthState();
  }

  Future<void> _checkAuthState() async {
    try {
      final currentUser = _firebaseService.currentUser;
      if (currentUser != null) {
        final UserModel? profile = await _firebaseService.getUserProfile(currentUser.uid);
        if (profile != null) {
          if (profile.mustChangePassword) {
            _homeScreen = const ChangePasswordScreen();
          } else {
            switch (profile.role) {
              case AppRoles.campaignCoordinator:
                _homeScreen = CampaignDashboard(user: profile);
                break;
              case AppRoles.brigadeCoordinator:
                _homeScreen = BrigadeDashboard(user: profile);
                break;
              case AppRoles.vaccinator:
                _homeScreen = VaccinatorDashboard(user: profile);
                break;
            }
          }
        }
      }
    } catch (_) {
      // Offline fallback: try to find any cached logged-in profile from SQLite
      // For simplicity, if offline and token is valid, let it fall back to login screen 
      // or try finding any cached profile.
    } finally {
      if (mounted) {
        setState(() {
          _initializing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.pets, size: 64, color: AppTheme.primary),
              SizedBox(height: 24),
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Inicializando campaña...', style: TextStyle(color: Colors.white60)),
            ],
          ),
        ),
      );
    }
    return _homeScreen;
  }
}
