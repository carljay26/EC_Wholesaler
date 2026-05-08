// lib/views/main_shell.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/providers.dart';
import '../utils/app_theme.dart';
import 'history/history_screen.dart';
import 'home/home_screen.dart';
import 'inventory/inventory_screen.dart';
import 'ordering/ordering_screen.dart';
import 'profile/profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  MainShellState createState() => MainShellState();
}

class MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  String? _loadedOrgId;
  bool _postWarmupRefreshScheduled = false;
  int _recoveryRunId = 0;

  final GlobalKey<OrderingScreenState> _orderingScreenKey =
      GlobalKey<OrderingScreenState>();

  /// Selects the bottom bar "Order" tab (index 2).
  void goToOrderingTab() {
    setState(() => _currentIndex = 2);
  }

  /// Opens Order and switches its inner tab to Products (after shell layout).
  void goToOrderingProductsTab() {
    setState(() => _currentIndex = 2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _orderingScreenKey.currentState?.goToProductsTab();
    });
  }

  /// Selects the bottom bar "Profile" tab (index 4).
  void goToProfileTab() {
    setState(() => _currentIndex = 4);
  }

  static MainShellState? maybeOf(BuildContext context) {
    return context.findAncestorStateOfType<MainShellState>();
  }

  List<Widget> get _screens => [
        const HomeScreen(),
        const InventoryScreen(),
        OrderingScreen(key: _orderingScreenKey),
        const HistoryScreen(),
        const ProfileScreen(),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyTenantAndLoad(context.read<AuthProvider>().orgId);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Always refresh from server when app returns to foreground.
      _applyTenantAndLoad(context.read<AuthProvider>().orgId, forceReload: true);
    }
  }

  void _applyTenantAndLoad(String? orgId, {bool forceReload = false}) {
    if (!mounted) return;
    if (orgId == null) {
      _recoveryRunId++;
      _loadedOrgId = null;
      _postWarmupRefreshScheduled = false;
      context.read<InventoryProvider>().setTenant(null);
      context.read<OrderProvider>().setTenant(null);
      context.read<BarbershopProvider>().setTenant(null);
      context.read<InventoryProvider>().loadProducts();
      context.read<OrderProvider>().loadOrders();
      context.read<BarbershopProvider>().load();
      return;
    }
    // After cold start, orgId can be restored from cache before FirebaseAuth
    // finishes restoring the signed-in user. Loading Firestore too early can
    // fail with auth/permission errors and leave empty lists.
    if (FirebaseAuth.instance.currentUser == null) {
      _loadedOrgId = null; // keep retrying until auth is ready
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        _applyTenantAndLoad(orgId);
      });
      return;
    }
    if (!forceReload && _loadedOrgId == orgId) return;
    _loadedOrgId = orgId;
    _recoveryRunId++;
    final recoveryRunId = _recoveryRunId;
    context.read<InventoryProvider>().setTenant(orgId);
    context.read<OrderProvider>().setTenant(orgId);
    context.read<BarbershopProvider>().setTenant(orgId);
    context.read<InventoryProvider>().loadProducts();
    context.read<OrderProvider>().loadOrders();
    context.read<BarbershopProvider>().load();
    // Cold-start safety: run one delayed refresh after the first load so data
    // does not stay at zero when the first request races auth restoration.
    if (!_postWarmupRefreshScheduled) {
      _postWarmupRefreshScheduled = true;
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (!mounted || _loadedOrgId != orgId) return;
        context.read<InventoryProvider>().loadProducts();
        context.read<OrderProvider>().loadOrders();
        context.read<BarbershopProvider>().load();
      });
    }
    _scheduleStartupDataRecovery(orgId: orgId, runId: recoveryRunId, attempt: 1);
  }

  void _scheduleStartupDataRecovery({
    required String orgId,
    required int runId,
    required int attempt,
  }) {
    if (attempt > 6) return;
    Future<void>.delayed(Duration(seconds: attempt <= 2 ? 2 : 3), () {
      if (!mounted) return;
      if (_loadedOrgId != orgId) return;
      if (_recoveryRunId != runId) return;
      final inv = context.read<InventoryProvider>();
      final ord = context.read<OrderProvider>();
      final barb = context.read<BarbershopProvider>();

      final hasAnyData =
          inv.products.isNotEmpty || ord.orders.isNotEmpty || barb.barbers.isNotEmpty;
      final stillLoading = inv.isLoading || ord.isLoading || barb.isLoading;
      if (hasAnyData || stillLoading) {
        _scheduleStartupDataRecovery(
          orgId: orgId,
          runId: runId,
          attempt: attempt + 1,
        );
        return;
      }

      // Recovery reload for cold-start race where first fetch can return empty.
      inv.loadProducts();
      ord.loadOrders();
      barb.load();
      _scheduleStartupDataRecovery(
        orgId: orgId,
        runId: runId,
        attempt: attempt + 1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final orgId = context.select<AuthProvider, String?>((a) => a.orgId);
    if (_loadedOrgId != orgId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyTenantAndLoad(orgId);
      });
    }
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.home_rounded,
                  outlineIcon: Icons.home_outlined,
                  label: 'Home',
                  index: 0,
                  current: _currentIndex,
                  onTap: () => setState(() => _currentIndex = 0),
                ),
                _NavItem(
                  icon: Icons.inventory_2_rounded,
                  outlineIcon: Icons.inventory_2_outlined,
                  label: 'Inventory',
                  index: 1,
                  current: _currentIndex,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                _OrderNavItem(
                  onTap: () => setState(() => _currentIndex = 2),
                  isSelected: _currentIndex == 2,
                ),
                _NavItem(
                  icon: Icons.history_rounded,
                  outlineIcon: Icons.history_outlined,
                  label: 'History',
                  index: 3,
                  current: _currentIndex,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
                _NavItem(
                  icon: Icons.person_rounded,
                  outlineIcon: Icons.person_outline_rounded,
                  label: 'Profile',
                  index: 4,
                  current: _currentIndex,
                  onTap: () => setState(() => _currentIndex = 4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon, outlineIcon;
  final String label;
  final int index, current;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.outlineIcon,
    required this.label,
    required this.index,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = index == current;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.border.withOpacity(0.35)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? icon : outlineIcon,
              color: selected ? AppColors.primary : AppColors.textHint,
              size: 22,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: selected ? AppColors.primary : AppColors.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderNavItem extends StatelessWidget {
  final VoidCallback onTap;
  final bool isSelected;
  const _OrderNavItem({required this.onTap, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryLight, AppColors.primaryDark],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.shopping_cart_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Order',
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: isSelected ? AppColors.primary : AppColors.textHint,
            ),
          ),
        ],
      ),
    );
  }
}
