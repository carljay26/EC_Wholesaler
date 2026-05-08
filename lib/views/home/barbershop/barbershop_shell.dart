import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../providers/providers.dart';
import '../../../utils/app_theme.dart';
import 'barbershop_modals.dart';
import 'barbershop_tabs.dart';

const List<String> kBarbershopTitles = [
  'Barber Shop',
  "Barber's List",
  'Add Cuts',
  'Overview',
  'History',
];

class BarbershopRecordScreen extends StatefulWidget {
  const BarbershopRecordScreen({super.key, this.initialTab = 0});

  /// 0 Home, 1 Barbers, 2 Cuts, 3 Overview, 4 History
  final int initialTab;

  @override
  State<BarbershopRecordScreen> createState() => _BarbershopRecordScreenState();
}

class _BarbershopRecordScreenState extends State<BarbershopRecordScreen> {
  late int _index;
  GlobalKey<BarbershopHistoryTabState>? _historyKey;
  GlobalKey<BarbershopOverviewTabState>? _overviewKey;

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 4);
    _historyKey = GlobalKey<BarbershopHistoryTabState>();
    _overviewKey = GlobalKey<BarbershopOverviewTabState>();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white.withValues(alpha: 0.95),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        bottom: null,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: _index == 1
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Barber's List",
                    style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${p.barbers.length} barbers',
                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              )
            : Text(
                kBarbershopTitles[_index],
                style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
              ),
        actions: [
          if (_index == 1)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ElevatedButton.icon(
                onPressed: () => showAddBarberDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
              ),
            ),
          if (_index == 4) ...[
            IconButton(
              icon: Icon(
                _historyKey?.currentState?.currentFilter != null
                    ? Icons.filter_alt_rounded
                    : Icons.filter_alt_outlined,
              ),
              onPressed: () async {
                await _historyKey?.currentState?.openFilterPicker();
                if (mounted) setState(() {});
              },
            ),
            if (_historyKey?.currentState?.currentFilter != null)
              IconButton(
                icon: const Icon(Icons.clear_rounded, color: AppColors.error),
                onPressed: () {
                  _historyKey?.currentState?.clearFilter();
                  setState(() {});
                },
              ),
          ],
          if (_index == 3) ...[
            // Overview always filters by a date (today by default), so the
            // filter icon is always shown as filled/active.
            IconButton(
              icon: const Icon(Icons.filter_alt_rounded),
              onPressed: () async {
                await _overviewKey?.currentState?.openFilterPicker();
                if (mounted) setState(() {});
              },
            ),
            // Clear button only appears when the user has picked a specific
            // past date; tapping it reverts to today.
            if (_overviewKey?.currentState?.currentFilter != null)
              IconButton(
                icon: const Icon(Icons.clear_rounded, color: AppColors.error),
                onPressed: () {
                  _overviewKey?.currentState?.clearFilter();
                  setState(() {});
                },
              ),
          ],
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          for (final child in [
            BarbershopHomeTab(
              onViewAllActivities: () => setState(() => _index = 4),
            ),
            const BarbershopBarbersListTab(),
            const BarbershopCutsTab(),
            BarbershopOverviewTab(key: _overviewKey),
            BarbershopHistoryTab(key: _historyKey),
          ])
            Padding(
              padding: EdgeInsets.zero,
              child: child,
            ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _BNav(
                  label: 'Home',
                  icon: Icons.home_rounded,
                  outline: Icons.home_outlined,
                  i: 0,
                  current: _index,
                  onTap: () => setState(() => _index = 0),
                ),
                _BNav(
                  label: 'Barbers',
                  icon: Icons.groups_2_rounded,
                  outline: Icons.groups_2_outlined,
                  i: 1,
                  current: _index,
                  onTap: () => setState(() => _index = 1),
                ),
                _CutsBNav(
                  onTap: () => setState(() => _index = 2),
                  isSelected: _index == 2,
                ),
                _BNav(
                  label: 'Overview',
                  icon: Icons.dashboard_rounded,
                  outline: Icons.dashboard_outlined,
                  i: 3,
                  current: _index,
                  onTap: () => setState(() => _index = 3),
                ),
                _BNav(
                  label: 'History',
                  icon: Icons.history_rounded,
                  outline: Icons.history_outlined,
                  i: 4,
                  current: _index,
                  onTap: () => setState(() => _index = 4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BNav extends StatelessWidget {
  const _BNav({
    required this.label,
    required this.icon,
    required this.outline,
    required this.i,
    required this.current,
    required this.onTap,
  });
  final String label;
  final IconData icon, outline;
  final int i, current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = i == current;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.border.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? icon : outline,
                size: 22,
                color: selected ? AppColors.primary : AppColors.textHint,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: selected ? AppColors.primary : AppColors.textHint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CutsBNav extends StatelessWidget {
  const _CutsBNav({required this.onTap, required this.isSelected});
  final VoidCallback onTap;
  final bool isSelected;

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
                  color: AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.content_cut_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Cuts',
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
