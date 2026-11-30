import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/ormawa_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OrmawaMobileApp());
}

class OrmawaMobileApp extends StatefulWidget {
  const OrmawaMobileApp({
    super.key,
    this.authService,
  });

  final AuthService? authService;

  @override
  State<OrmawaMobileApp> createState() => _OrmawaMobileAppState();
}

class _OrmawaMobileAppState extends State<OrmawaMobileApp> {
  late final AuthService _authService;
  late final OrmawaRepository _repository;
  late final bool _ownsAuthService;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? AuthService();
    _repository = OrmawaRepository(_authService.apiClient);
    if (!_authService.isInitialized) {
      _authService.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ormawa TRPL Polmed',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: ListenableBuilder(
        listenable: _authService,
        builder: (context, _) {
          if (!_authService.isInitialized) {
            return Scaffold(
              body: Container(
                decoration: const BoxDecoration(
                  gradient: AppTheme.heroGradient,
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BrandLogoBadge(size: 56, iconSize: 30),
                      SizedBox(height: 16),
                      Text(
                        'Ormawa TRPL Polmed',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 14),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppTheme.accentGlow,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (!_authService.isAuthenticated) {
            return LoginScreen(authService: _authService);
          }

          return HomeShell(
            authService: _authService,
            repository: _repository,
          );
        },
      ),
    );
  }
}
