// lib/views/home/home_screen.dart
import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../constants/product_image_catalog.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/app_theme.dart';
import '../../utils/currency_format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/order_detail_sheet.dart';
import '../../widgets/product_image.dart';
import '../main_shell.dart';
import 'barbershop_record_screen.dart';
import 'recent_activity_screen.dart';
import 'top_sellers_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _reportTab = 0; // 0=daily, 1=weekly, 2=monthly, 3=custom
  Timer? _clockTimer;
  String _animatedGreeting = '';
  bool _stopGreetingLoop = false;
  DateTimeRange? _customRange;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {});
    });
    _runGreetingLoop();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _stopGreetingLoop = true;
    super.dispose();
  }

  String _baseGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  List<String> _greetingSequence() => [
    _baseGreeting(),
    'I hope your day is going great.',
    'Keep going, you are doing great!',
    'Wishing you smooth and fast transactions.',
    'More sales and success today!',
  ];

  Future<void> _runGreetingLoop() async {
    while (mounted && !_stopGreetingLoop) {
      final messages = _greetingSequence();
      for (final message in messages) {
        if (!mounted || _stopGreetingLoop) return;
        for (int i = 1; i <= message.length; i++) {
          if (!mounted || _stopGreetingLoop) return;
          setState(() => _animatedGreeting = message.substring(0, i));
          await Future<void>.delayed(const Duration(milliseconds: 85));
        }
        if (!mounted || _stopGreetingLoop) return;
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        if (!mounted || _stopGreetingLoop) return;
        setState(() => _animatedGreeting = '');
        await Future<void>.delayed(const Duration(milliseconds: 320));
      }
    }
  }

  String _topSellerImagePath(String productName, List<ProductModel> products) {
    for (final p in products) {
      if (p.name == productName && p.imagePath.isNotEmpty) {
        return p.imagePath;
      }
    }
    return ProductImageCatalog.assetForDisplayName(productName);
  }

  Future<void> _pickCustomGraphRange() async {
    final now = DateTime.now();
    DateTime start =
        _customRange?.start ??
        DateTime(now.year, now.month, now.day).subtract(
          const Duration(days: 6),
        );
    DateTime end =
        _customRange?.end ?? DateTime(now.year, now.month, now.day);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Custom Sales Range',
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.date_range_rounded, size: 16),
                            label: Text(
                              DateFormat('MMM d, yyyy').format(start),
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: start,
                                firstDate: DateTime(2024),
                                lastDate: now,
                                builder: (ctx, child) => Theme(
                                  data: Theme.of(ctx).copyWith(
                                    colorScheme: const ColorScheme.light(
                                      primary: AppColors.primary,
                                    ),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (picked == null) return;
                              setModalState(() {
                                start = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                );
                                if (end.isBefore(start)) end = start;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.date_range_rounded, size: 16),
                            label: Text(
                              DateFormat('MMM d, yyyy').format(end),
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: end,
                                firstDate: start,
                                lastDate: now,
                                builder: (ctx, child) => Theme(
                                  data: Theme.of(ctx).copyWith(
                                    colorScheme: const ColorScheme.light(
                                      primary: AppColors.primary,
                                    ),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (picked == null) return;
                              setModalState(() {
                                end = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                );
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          setState(() {
                            _customRange = DateTimeRange(start: start, end: end);
                            _reportTab = 3;
                          });
                        },
                        child: Text(
                          'Apply',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Map<String, double> _customRangeSales(List<OrderModel> source, DateTimeRange range) {
    final start = DateTime(range.start.year, range.start.month, range.start.day);
    final end = DateTime(range.end.year, range.end.month, range.end.day);
    final result = <String, double>{};
    for (DateTime d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      final next = d.add(const Duration(days: 1));
      final key = '${d.month}/${d.day}';
      result[key] = source
          .where((o) => !o.createdAt.isBefore(d) && o.createdAt.isBefore(next))
          .fold(0.0, (s, o) => s + o.totalAmount);
    }
    return result;
  }

  double _unitProfitForItem(OrderItem item, List<ProductModel> inventoryProducts) {
    final snapshotProfit = item.product.profit;
    if (snapshotProfit > 0) return snapshotProfit;
    for (final p in inventoryProducts) {
      if (p.id == item.product.id && p.profit > 0) return p.profit;
    }
    for (final p in inventoryProducts) {
      if (p.name.toLowerCase() == item.product.name.toLowerCase() && p.profit > 0) {
        return p.profit;
      }
    }
    return 0;
  }

  double _profitForRange({
    required List<OrderModel> orders,
    required DateTime start,
    required DateTime endInclusive,
    required List<ProductModel> inventoryProducts,
  }) {
    final startDate = DateTime(start.year, start.month, start.day);
    final endDate = DateTime(endInclusive.year, endInclusive.month, endInclusive.day)
        .add(const Duration(days: 1));
    return orders
        .where((o) => !o.createdAt.isBefore(startDate) && o.createdAt.isBefore(endDate))
        .fold<double>(
          0,
          (sum, order) =>
              sum +
              order.items.fold<double>(
                0,
                (s, item) =>
                    s + (_unitProfitForItem(item, inventoryProducts) * item.quantity),
              ),
        );
  }

  DateTime _startOfWeek(DateTime d) {
    final date = DateTime(d.year, d.month, d.day);
    return date.subtract(Duration(days: date.weekday - DateTime.monday));
  }

  Future<void> _showProfitFilterSheet(
    BuildContext context, {
    required List<OrderModel> orders,
    required List<ProductModel> inventoryProducts,
  }) async {
    DateTime start = DateTime.now();
    DateTime end = DateTime.now();
    String mode = 'today';

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final now = DateTime.now();
            if (mode == 'today') {
              start = DateTime(now.year, now.month, now.day);
              end = start;
            } else if (mode == 'weekly') {
              start = _startOfWeek(now);
              end = start.add(const Duration(days: 6));
            } else if (mode == 'monthly') {
              start = DateTime(now.year, now.month, 1);
              end = DateTime(now.year, now.month + 1, 0);
            }

            final profit = _profitForRange(
              orders: orders,
              start: start,
              endInclusive: end,
              inventoryProducts: inventoryProducts,
            );

            return SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Profit Filter',
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _modeChip('Today', mode == 'today', () {
                          setModalState(() => mode = 'today');
                        }),
                        const SizedBox(width: 8),
                        _modeChip('Weekly', mode == 'weekly', () {
                          setModalState(() => mode = 'weekly');
                        }),
                        const SizedBox(width: 8),
                        _modeChip('Monthly', mode == 'monthly', () {
                          setModalState(() => mode = 'monthly');
                        }),
                        const SizedBox(width: 8),
                        _modeChip('Custom', mode == 'custom', () {
                          setModalState(() => mode = 'custom');
                        }),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (mode == 'custom')
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.date_range_rounded, size: 16),
                              label: Text(
                                DateFormat('MMM d, yyyy').format(start),
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: start,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    start = DateTime(picked.year, picked.month, picked.day);
                                    if (end.isBefore(start)) end = start;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.date_range_rounded, size: 16),
                              label: Text(
                                DateFormat('MMM d, yyyy').format(end),
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: end,
                                  firstDate: start,
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    end = DateTime(picked.year, picked.month, picked.day);
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      )
                    else
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Range: ${DateFormat('MMM d, yyyy').format(start)} to ${DateFormat('MMM d, yyyy').format(end)}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF34D399), Color(0xFF059669)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Profit (${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d').format(end)})',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatPhp(profit),
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'Close',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _modeChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.lightGray,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orders = context.watch<OrderProvider>();
    final inventory = context.watch<InventoryProvider>();
    final currentTime = DateFormat('h:mm a').format(DateTime.now());
    final activeCustomRange =
        _customRange ??
        DateTimeRange(
          start: DateTime.now().subtract(const Duration(days: 6)),
          end: DateTime.now(),
        );
    final Map<String, double> chartData = switch (_reportTab) {
      0 => orders.getDailySales(),
      1 => orders.getWeeklyChartSevenWeeks(),
      2 => orders.getMonthlyChartSevenMonths(),
      _ => _customRangeSales(orders.orders, activeCustomRange),
    };
    final double summaryAmount = switch (_reportTab) {
      0 => orders.todaySales,
      1 => orders.weeklySales,
      2 => orders.monthlySales,
      _ => chartData.values.fold(0.0, (s, v) => s + v),
    };
    final maxY = chartData.values.isEmpty
        ? 100.0
        : chartData.values.reduce((a, b) => a > b ? a : b);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await orders.loadOrders();
          await inventory.loadProducts();
        },
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              automaticallyImplyLeading: false,
              expandedHeight: 140,
              floating: true,
              snap: true,
              backgroundColor: AppColors.surface,
              elevation: 0,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 52, 20, 16),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          currentTime,
                          style: GoogleFonts.poppins(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            _animatedGreeting,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            auth.user?.fullName ?? 'Admin',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16, top: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => MainShellState.maybeOf(context)?.goToProfileTab(),
                    child: CircleAvatar(
                      backgroundColor: Colors.white.withOpacity(0.2),
                      radius: 18,
                      child: Text(
                        (auth.user?.fullName.isNotEmpty ?? false)
                            ? auth.user!.fullName[0].toUpperCase()
                            : 'A',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Today\'s Sales',
                          value: formatPhp(orders.todaySales, fractionDigits: 0),
                          icon: Icons.today_rounded,
                          color: AppColors.primary,
                          subtitle: 'TODAY',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Total Products',
                          value: '${inventory.products.length}',
                          icon: Icons.inventory_2_rounded,
                          color: AppColors.info,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Today\'s Profit',
                          value: formatPhp(
                            _profitForRange(
                              orders: orders.orders,
                              start: DateTime.now(),
                              endInclusive: DateTime.now(),
                              inventoryProducts: inventory.products,
                            ),
                            fractionDigits: 0,
                          ),
                          icon: Icons.trending_up_rounded,
                          color: AppColors.success,
                          onTap: () => _showProfitFilterSheet(
                            context,
                            orders: orders.orders,
                            inventoryProducts: inventory.products,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Barber Shop',
                          value: 'Open',
                          icon: Icons.content_cut_rounded,
                          color: AppColors.warning,
                          onTap: () {
                            final barberProvider = context.read<BarbershopProvider>();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChangeNotifierProvider<BarbershopProvider>.value(
                                  value: barberProvider,
                                  child: const BarbershopRecordScreen(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Sales Overview'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: ['Daily', 'Weekly', 'Monthly']
                                .asMap()
                                .entries
                                .map(
                                  (e) => Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: CategoryChip(
                                      label: e.value,
                                      selected: _reportTab == e.key,
                                      onTap: () => setState(() => _reportTab = e.key),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CategoryChip(
                        label: 'Custom',
                        selected: _reportTab == 3,
                        onTap: _pickCustomGraphRange,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _reportTab == 0
                              ? '7-Day Sales (by day)'
                              : _reportTab == 1
                              ? 'Last 7 weeks (Mon–Sun)'
                              : _reportTab == 2
                              ? 'Last 7 months'
                              : 'Custom: ${DateFormat('MMM d').format(activeCustomRange.start)} - ${DateFormat('MMM d').format(activeCustomRange.end)}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatPhp(summaryAmount),
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 160,
                          child: BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              maxY: maxY + (maxY * 0.2),
                              barGroups: chartData.entries
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map((e) {
                                    return BarChartGroupData(
                                      x: e.key,
                                      barRods: [
                                        BarChartRodData(
                                          toY: e.value.value,
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppColors.primaryLight,
                                              AppColors.primary,
                                            ],
                                            begin: Alignment.bottomCenter,
                                            end: Alignment.topCenter,
                                          ),
                                          width: 20,
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                top: Radius.circular(6),
                                              ),
                                        ),
                                      ],
                                    );
                                  })
                                  .toList(),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (v) => FlLine(
                                  color: AppColors.border,
                                  strokeWidth: 1,
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                leftTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 28,
                                    getTitlesWidget: (v, _) {
                                      final keys = chartData.keys.toList();
                                      if (v.toInt() < keys.length) {
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Text(
                                            keys[v.toInt()],
                                            style: GoogleFonts.poppins(
                                              fontSize: 9,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox();
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SectionHeader(
                    title: 'Top Sellers',
                    action: 'View All',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TopSellersScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ...orders.getMostSoldProducts().asMap().entries.map((e) {
                    final rank = e.key + 1;
                    final item = e.value;
                    final thumbPath = _topSellerImagePath(
                      item.key,
                      inventory.products,
                    );
                    final rankBg = rank == 1
                        ? const Color(0xFFFFD700).withOpacity(0.2)
                        : rank == 2
                        ? const Color(0xFFC0C0C0).withOpacity(0.2)
                        : const Color(0xFFCD7F32).withOpacity(0.2);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: rankBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ProductThumbnail(
                                imagePath: thumbPath,
                                size: 40,
                                borderRadius: 8,
                                placeholderBackground: rankBg,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.key,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.value} sold',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 20),
                  SectionHeader(
                    title: 'Recent Activity',
                    action: 'See All',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RecentActivityScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ...orders.orders
                      .take(5)
                      .map(
                        (order) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            onTap: () =>
                                showOrderDetailBottomSheet(context, order),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.receipt_rounded,
                                    color: AppColors.success,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        order.id,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        DateFormat(
                                          'MMM d, h:mm a',
                                        ).format(order.createdAt),
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatPhp(order.totalAmount),
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 80),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

