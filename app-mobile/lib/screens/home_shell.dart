import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../services/auth_service.dart';
import '../services/ormawa_repository.dart';
import '../widgets/app_sidebar_drawer.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';
import 'ukm_detail_screen.dart';
import 'ukm_list_screen.dart';
import 'users_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.authService,
    required this.repository,
  });

  final AuthService authService;
  final OrmawaRepository repository;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openMyUkm() {
    final managedId = widget.authService.user?.idUkm;
    if (managedId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UkmDetailScreen(
          ukmId: managedId,
          authService: widget.authService,
          repository: widget.repository,
        ),
      ),
    );
  }

  void _openUsersScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UsersScreen(repository: widget.repository),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.user;
    final hasMyUkm = user != null && user.isPengurus && user.idUkm != null;

    final activeKey = switch (_index) {
      0 => 'dashboard',
      1 => 'ukm',
      _ => 'profile',
    };

    final pages = [
      DashboardScreen(
        authService: widget.authService,
        repository: widget.repository,
        onOpenDrawer: _openDrawer,
        onNavigateToUkmList: () => setState(() => _index = 1),
      ),
      UkmListScreen(
        authService: widget.authService,
        repository: widget.repository,
        onOpenDrawer: _openDrawer,
      ),
      ProfileScreen(
        authService: widget.authService,
        onOpenDrawer: _openDrawer,
      ),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: AppSidebarDrawer(
        authService: widget.authService,
        activeKey: activeKey,
        onSelectDashboard: () => setState(() => _index = 0),
        onSelectUkmList: () => setState(() => _index = 1),
        onSelectProfile: () => setState(() => _index = 2),
        onSelectUsers: (user?.isAdmin ?? false) ? _openUsersScreen : null,
        onSelectMyUkm: hasMyUkm ? _openMyUkm : null,
      ),
      body: IndexedStack(
        index: _index,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.cardBorder)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.apartment_outlined),
              selectedIcon: Icon(Icons.apartment),
              label: 'Data Ormawa',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
