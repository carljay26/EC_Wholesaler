import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../providers/providers.dart';
import '../../../utils/app_theme.dart';
import '../../../utils/currency_format.dart';
import '../../../widgets/app_widgets.dart';
import 'barbershop_modals.dart';

enum _IncomeFilterType { daily, weekly, monthly, custom }

class BarbershopHomeTab extends StatefulWidget {
  const BarbershopHomeTab({
    super.key,
    this.onViewAllActivities,
  });

  final VoidCallback? onViewAllActivities;

  @override
  State<BarbershopHomeTab> createState() => _BarbershopHomeTabState();
}

class _BarbershopHomeTabState extends State<BarbershopHomeTab> {
  _IncomeFilterType _incomeFilter = _IncomeFilterType.daily;
  DateTimeRange? _customIncomeRange;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    if (p.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    final activities = p.historyEntriesNewestFirst.take(7).toList();
    final incomeData = _computeIncomeData(p);
    final todayData = _computeIncomeDataForRange(
      p,
      DateTime.now(),
      DateTime.now(),
    );
    final chartData = _incomeChartData(p);
    final summaryAmount = chartData.values.fold<double>(0, (sum, v) => sum + v);
    final maxY = chartData.values.isEmpty
        ? 100.0
        : chartData.values.reduce((a, b) => a > b ? a : b);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: p.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  title: 'Today\'s Income',
                  value: formatPhp(todayData.income, fractionDigits: 0),
                  icon: Icons.payments_rounded,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  title: 'Haircut',
                  value: formatPhp(p.haircutPrice, fractionDigits: 0),
                  icon: Icons.content_cut_rounded,
                  color: AppColors.primary,
                  onTap: () => showEditHaircutPriceDialog(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  title: 'Today\'s Profit',
                  value: formatPhp(todayData.profit, fractionDigits: 0),
                  icon: Icons.trending_up_rounded,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  title: 'Barbers',
                  value: '${p.totalBarberCount}',
                  icon: Icons.groups_2_rounded,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SectionHeader(title: 'Barber Time'),
              TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BarbershopTimeScreen(),
                    ),
                  );
                },
                child: Text(
                  'View all',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (p.barbers.isEmpty)
            Text(
              'No barbers yet.',
              style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary),
            )
          else
            ...p.barbers.map(
              (b) {
                final active = b.isTimedIn();
                final latestIn = b.timeLogs.isEmpty ? null : b.timeLogs.last.timeIn;
                final latestOut = b.timeLogs.isEmpty ? null : b.timeLogs.last.timeOut;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.name,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _timeLabel(latestIn, latestOut),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => p.toggleTimeInOut(b.id),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                active ? AppColors.primary : AppColors.success,
                          ),
                          child: Text(
                            active ? 'Time Out' : 'Time In',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Income Overview'),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _IncomeFilterChip(
                  label: 'Daily',
                  selected: _incomeFilter == _IncomeFilterType.daily,
                  onTap: () => setState(() => _incomeFilter = _IncomeFilterType.daily),
                ),
                const SizedBox(width: 8),
                _IncomeFilterChip(
                  label: 'Weekly',
                  selected: _incomeFilter == _IncomeFilterType.weekly,
                  onTap: () => setState(() => _incomeFilter = _IncomeFilterType.weekly),
                ),
                const SizedBox(width: 8),
                _IncomeFilterChip(
                  label: 'Monthly',
                  selected: _incomeFilter == _IncomeFilterType.monthly,
                  onTap: () => setState(() => _incomeFilter = _IncomeFilterType.monthly),
                ),
                const SizedBox(width: 8),
                _IncomeFilterChip(
                  label: _incomeFilter == _IncomeFilterType.custom &&
                          _customIncomeRange != null
                      ? _customLabel(_customIncomeRange!)
                      : 'Custom',
                  selected: _incomeFilter == _IncomeFilterType.custom,
                  onTap: _pickCustomRange,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _incomeFilter == _IncomeFilterType.daily
                      ? '7-Day Income (by day)'
                      : _incomeFilter == _IncomeFilterType.weekly
                          ? 'Last 7 weeks (Mon–Sun)'
                          : _incomeFilter == _IncomeFilterType.monthly
                              ? 'Last 7 months'
                              : 'Custom: ${DateFormat('MMM d').format(_customIncomeRange?.start ?? DateTime.now())} - ${DateFormat('MMM d').format(_customIncomeRange?.end ?? DateTime.now())}',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatPhp(summaryAmount, fractionDigits: 0),
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                _OverviewRow(label: 'Cuts', value: '${incomeData.cuts}'),
                _OverviewRow(
                  label: 'Owner Profit',
                  value: formatPhp(incomeData.profit, fractionDigits: 0),
                ),
                const SizedBox(height: 14),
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
                          .map(
                            (e) => BarChartGroupData(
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
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                              ],
                            ),
                          )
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
                                  padding: const EdgeInsets.only(top: 4),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SectionHeader(title: 'Activities'),
              TextButton(
                onPressed: widget.onViewAllActivities,
                child: Text(
                  'View all',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (activities.isEmpty)
            Text(
              'No cuts or cash advances yet.',
              style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary),
            )
          else
            ...activities.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      e.type == 'cut' ? Icons.content_cut_rounded : Icons.money_off_csred_outlined,
                      color: e.type == 'cut' ? AppColors.primary : AppColors.error,
                    ),
                    title: Text(
                      e.type == 'cut'
                          ? '+${e.cutCount} cuts (${(e.cutType ?? 'regular') == 'ot' ? 'OT' : 'Not OT'}) — ${e.barberName}'
                          : e.note ?? 'Cash advance',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      DateFormat('MMM d, y • h:mm a').format(e.at),
                      style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    trailing: e.type == 'advance'
                        ? Text(
                            formatPhp(e.amount ?? 0, fractionDigits: 0),
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              color: AppColors.error,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _customIncomeRange ?? DateTimeRange(start: now, end: now),
    );
    if (picked == null) return;
    setState(() {
      _customIncomeRange = picked;
      _incomeFilter = _IncomeFilterType.custom;
    });
  }

  String _customLabel(DateTimeRange range) {
    final f = DateFormat('MMM d');
    return '${f.format(range.start)} - ${f.format(range.end)}';
  }

  _IncomeData _computeIncomeData(BarbershopProvider p) {
    final now = DateTime.now();
    late final DateTime start;
    late final DateTime endExclusive;

    switch (_incomeFilter) {
      case _IncomeFilterType.daily:
        start = DateTime(now.year, now.month, now.day);
        endExclusive = start.add(const Duration(days: 1));
        break;
      case _IncomeFilterType.weekly:
        start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: now.weekday - DateTime.monday));
        endExclusive = start.add(const Duration(days: 7));
        break;
      case _IncomeFilterType.monthly:
        start = DateTime(now.year, now.month, 1);
        endExclusive = DateTime(now.year, now.month + 1, 1);
        break;
      case _IncomeFilterType.custom:
        if (_customIncomeRange == null) {
          start = DateTime(now.year, now.month, now.day);
          endExclusive = start.add(const Duration(days: 1));
        } else {
          start = DateTime(
            _customIncomeRange!.start.year,
            _customIncomeRange!.start.month,
            _customIncomeRange!.start.day,
          );
          endExclusive = DateTime(
            _customIncomeRange!.end.year,
            _customIncomeRange!.end.month,
            _customIncomeRange!.end.day,
          ).add(const Duration(days: 1));
        }
        break;
    }

    return _computeIncomeDataForRange(
      p,
      start,
      endExclusive.subtract(const Duration(milliseconds: 1)),
    );
  }

  _IncomeData _computeIncomeDataForRange(
    BarbershopProvider p,
    DateTime startInclusive,
    DateTime endInclusive,
  ) {
    final start = DateTime(
      startInclusive.year,
      startInclusive.month,
      startInclusive.day,
    );
    final endExclusive = DateTime(
      endInclusive.year,
      endInclusive.month,
      endInclusive.day,
    ).add(const Duration(days: 1));
    var cuts = 0;
    var income = 0.0;
    var profit = 0.0;
    for (final b in p.barbers) {
      final filteredSessions = b.cutSessions
          .where(
            (s) => !s.createdAt.isBefore(start) && s.createdAt.isBefore(endExclusive),
          );
      final filteredCuts = filteredSessions.fold<int>(0, (sum, s) => sum + s.count);
      final filteredShare = filteredSessions.fold<double>(0, (sum, s) {
        final rate = s.resolvedType == 'ot' ? b.overtimeRate : b.sharePerCut;
        return sum + (s.count * rate);
      });
      cuts += filteredCuts;
      income += filteredCuts * p.haircutPrice;
      profit += (filteredCuts * p.haircutPrice) - filteredShare;
    }
    return _IncomeData(cuts: cuts, income: income, profit: profit);
  }

  Map<String, double> _incomeChartData(BarbershopProvider p) {
    final now = DateTime.now();
    final result = <String, double>{};
    if (_incomeFilter == _IncomeFilterType.daily) {
      for (int i = 6; i >= 0; i--) {
        final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
        final data = _computeIncomeDataForRange(p, d, d);
        result['${d.month}/${d.day}'] = data.income;
      }
      return result;
    }
    if (_incomeFilter == _IncomeFilterType.weekly) {
      final thisWeekStart = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - DateTime.monday));
      for (int w = 6; w >= 0; w--) {
        final start = thisWeekStart.subtract(Duration(days: 7 * w));
        final end = start.add(const Duration(days: 6));
        final data = _computeIncomeDataForRange(p, start, end);
        result['${start.month}/${start.day}'] = data.income;
      }
      return result;
    }
    if (_incomeFilter == _IncomeFilterType.monthly) {
      for (int i = 6; i >= 0; i--) {
        final start = DateTime(now.year, now.month - i, 1);
        final end = DateTime(start.year, start.month + 1, 0);
        final data = _computeIncomeDataForRange(p, start, end);
        result['${start.month}/${start.year % 100}'] = data.income;
      }
      return result;
    }
    final customRange = _customIncomeRange ??
        DateTimeRange(
          start: DateTime(now.year, now.month, now.day),
          end: DateTime(now.year, now.month, now.day),
        );
    for (DateTime d = DateTime(
          customRange.start.year,
          customRange.start.month,
          customRange.start.day,
        );
        !d.isAfter(
          DateTime(customRange.end.year, customRange.end.month, customRange.end.day),
        );
        d = d.add(const Duration(days: 1))) {
      final data = _computeIncomeDataForRange(p, d, d);
      result['${d.month}/${d.day}'] = data.income;
    }
    return result;
  }

  String _timeLabel(DateTime? lastIn, DateTime? lastOut) {
    if (lastIn == null) return 'No time logs yet';
    final f = DateFormat('h:mm a');
    final inText = f.format(lastIn);
    final outText = lastOut == null ? '---' : f.format(lastOut);
    return 'IN $inText  |  OUT $outText';
  }
}

class _IncomeFilterChip extends StatelessWidget {
  const _IncomeFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _IncomeData {
  const _IncomeData({
    required this.cuts,
    required this.income,
    required this.profit,
  });

  final int cuts;
  final double income;
  final double profit;
}

class BarbershopBarbersListTab extends StatefulWidget {
  const BarbershopBarbersListTab({super.key});

  @override
  State<BarbershopBarbersListTab> createState() => _BarbershopBarbersListTabState();
}

class _BarbershopBarbersListTabState extends State<BarbershopBarbersListTab> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    final list = p.barbers
        .where(
          (b) => b.name.toLowerCase().contains(_q.trim().toLowerCase()),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextFormField(
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: 'Search barbers...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textHint, size: 20),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
          ),
        ),
        Expanded(
          child: p.isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : list.isEmpty
                  ? EmptyState(
                      icon: Icons.people_outline_rounded,
                      title: _q.isEmpty ? 'No barbers' : 'No matches',
                      subtitle: 'Tap Add to create a barber',
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: p.load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final b = list[i];
                          return _BarberInventoryStyleCard(
                            b: b,
                            onEdit: () => showEditBarberDialog(context, b),
                            onDelete: () => _confirmDelete(context, p, b),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext c, BarbershopProvider p, BarberRecord b) {
    showDialog(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete barber?'),
        content: Text('Remove ${b.name} from the list?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              p.deleteBarber(b.id);
              Navigator.pop(ctx);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _BarberInventoryStyleCard extends StatelessWidget {
  const _BarberInventoryStyleCard({
    required this.b,
    required this.onEdit,
    required this.onDelete,
  });
  final BarberRecord b;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            child: Text(
              _firstLetter(b.name),
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.name,
                  style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Share: ${formatPhp(b.sharePerCut)}',
                  style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                ),
                Text(
                  'Overtime: ${formatPhp(b.overtimeRate)}',
                  style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 20)),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
          ),
        ],
      ),
    );
  }

  String _firstLetter(String name) {
    final t = name.trim();
    if (t.isEmpty) return '?';
    return t.substring(0, 1).toUpperCase();
  }
}

class BarbershopCutsTab extends StatefulWidget {
  const BarbershopCutsTab({super.key});

  @override
  State<BarbershopCutsTab> createState() => _BarbershopCutsTabState();
}

class _BarbershopCutsTabState extends State<BarbershopCutsTab> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (_searchCtrl.text == _searchQuery) return;
      setState(() => _searchQuery = _searchCtrl.text);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    var barbers = p.barbers;
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      barbers = barbers.where((b) => b.name.toLowerCase().contains(q)).toList();
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            style: GoogleFonts.poppins(fontSize: 15, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search barbers',
              hintStyle: GoogleFonts.poppins(fontSize: 14, color: AppColors.textHint),
              isDense: true,
              filled: true,
              fillColor: AppColors.lightGray,
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 22),
              suffixIcon: _searchQuery.trim().isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
          ),
        ),
        Expanded(
          child: p.isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : barbers.isEmpty
                  ? EmptyState(
                      icon: Icons.content_cut_outlined,
                      title: q.isNotEmpty ? 'No matches' : 'No barbers',
                      subtitle: 'Add barbers in the Barbers tab first',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: barbers.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final b = barbers[i];
                        return AppCard(
                          padding: EdgeInsets.zero,
                          onTap: () => showBarberCutCashModal(context, b),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                  child: Text(
                                    _firstLetter(b.name),
                                    style: GoogleFonts.poppins(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        b.name,
                                        style: GoogleFonts.poppins(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Share: ${formatPhp(b.sharePerCut)}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        'Overtime: ${formatPhp(b.overtimeRate)}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        'Cuts today: ${_cutsToday(b)}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.primaryLight,
                                        AppColors.primary,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  String _firstLetter(String name) {
    final t = name.trim();
    if (t.isEmpty) return '?';
    return t.substring(0, 1).toUpperCase();
  }

  int _cutsToday(BarberRecord barber) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return barber.cutSessions
        .where((s) => !s.createdAt.isBefore(start) && s.createdAt.isBefore(end))
        .fold<int>(0, (sum, s) => sum + s.count);
  }
}

class BarbershopOverviewTab extends StatefulWidget {
  const BarbershopOverviewTab({super.key});

  @override
  State<BarbershopOverviewTab> createState() => BarbershopOverviewTabState();
}

class BarbershopOverviewTabState extends State<BarbershopOverviewTab> {
  DateTime? _filter;
  DateTime? get currentFilter => _filter;

  bool _isAllowanceNote(String note) =>
      note.trim().toLowerCase() == 'allowance';

  Future<void> openFilterPicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filter ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (_, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _filter = picked);
    }
  }

  void clearFilter() {
    if (_filter == null) return;
    setState(() => _filter = null);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    if (p.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    final today = DateTime.now();
    final effectiveFilter = _filter == null
        ? DateTime(today.year, today.month, today.day)
        : DateTime(_filter!.year, _filter!.month, _filter!.day);
    int filteredCutsFor(BarberRecord b) {
      return b.cutSessions
          .where((s) => _sameDay(s.createdAt, effectiveFilter))
          .fold<int>(0, (sum, s) => sum + s.count);
    }

    double filteredShareFor(BarberRecord b) {
      final sessions = b.cutSessions.where((s) => _sameDay(s.createdAt, effectiveFilter));
      final hasSessions = sessions.isNotEmpty;
      if (!hasSessions) return filteredCutsFor(b) * b.sharePerCut;
      return sessions.fold<double>(0, (sum, s) {
        final rate = s.resolvedType == 'ot' ? b.overtimeRate : b.sharePerCut;
        return sum + (s.count * rate);
      });
    }

    double filteredAdvanceFor(BarberRecord b) {
      return b.deductions
          .where((d) => _sameDay(d.createdAt, effectiveFilter))
          .where((d) => !_isAllowanceNote(d.note))
          .fold<double>(0, (sum, d) => sum + d.amount);
    }

    double filteredAllowanceFor(BarberRecord b) {
      return b.deductions
          .where((d) => _sameDay(d.createdAt, effectiveFilter))
          .where((d) => _isAllowanceNote(d.note))
          .fold<double>(0, (sum, d) => sum + d.amount);
    }

    final totalCuts = p.barbers.fold<int>(0, (sum, b) => sum + filteredCutsFor(b));
    final ownerProfit = p.barbers.fold<double>(
      0,
      (sum, b) => sum + ((filteredCutsFor(b) * p.haircutPrice) - filteredShareFor(b)),
    );

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: p.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.border.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Showing: ${DateFormat('MMMM d, yyyy').format(effectiveFilter)}',
                  style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          _overviewGradientSummaryTile(
            label: 'Total Cuts',
            value: '$totalCuts',
            icon: Icons.content_cut_rounded,
            colors: const [AppColors.primaryLight, AppColors.primary],
          ),
          const SizedBox(height: 10),
          _overviewGradientSummaryTile(
            label: 'Owner Total Profit',
            value: formatPhp(ownerProfit),
            icon: Icons.trending_up_rounded,
            colors: const [Color(0xFF34D399), Color(0xFF059669)],
          ),
          const SizedBox(height: 12),
          if (p.barbers.isEmpty)
            const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No data',
              subtitle: 'Add barbers to see overview',
            )
          else
            ...p.barbers.map((b) {
              final cuts = filteredCutsFor(b);
              final adv = filteredAdvanceFor(b);
              final allowance = filteredAllowanceFor(b);
              final share = filteredShareFor(b);
              final net = share - adv + allowance;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => showOverviewBarberDialog(
                    context,
                    b,
                    filterDate: effectiveFilter,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.name, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      _oRow('Total cuts', '$cuts'),
                      _oRow('Shares', formatPhp(share)),
                      _oRow(
                        'Cash advance',
                        formatPhp(adv),
                        color: AppColors.error,
                      ),
                      if (allowance > 0)
                        _oRow(
                          'Allowance',
                          formatPhp(allowance),
                          color: AppColors.warning,
                        ),
                      const Divider(height: 16),
                      _oRow('Total share', formatPhp(net), color: AppColors.success, strong: true),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _oRow(String a, String v, {Color? color, bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(a, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
          Text(
            v,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewGradientSummaryTile({
    required String label,
    required String value,
    required IconData icon,
    required List<Color> colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.95),
              ),
            ),
          ),
          Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class BarbershopHistoryTab extends StatefulWidget {
  const BarbershopHistoryTab({super.key});

  @override
  State<BarbershopHistoryTab> createState() => BarbershopHistoryTabState();
}

class BarbershopTimeScreen extends StatelessWidget {
  const BarbershopTimeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Barber Time',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
      body: p.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: p.load,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: p.barbers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final b = p.barbers[i];
                  final active = b.isTimedIn();
                  final latestIn = b.timeLogs.isEmpty ? null : b.timeLogs.last.timeIn;
                  final latestOut = b.timeLogs.isEmpty ? null : b.timeLogs.last.timeOut;
                  return AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.name,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _timeLabel(latestIn, latestOut),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => p.toggleTimeInOut(b.id),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: active ? AppColors.primary : AppColors.success,
                          ),
                          child: Text(
                            active ? 'Time Out' : 'Time In',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }

  String _timeLabel(DateTime? lastIn, DateTime? lastOut) {
    if (lastIn == null) return 'No time logs yet';
    final f = DateFormat('h:mm a');
    final inText = f.format(lastIn);
    final outText = lastOut == null ? '---' : f.format(lastOut);
    return 'IN $inText  |  OUT $outText';
  }
}

class BarbershopHistoryTabState extends State<BarbershopHistoryTab> {
  DateTime? _filter;
  DateTime? get currentFilter => _filter;

  Future<void> openFilterPicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filter ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (_, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  void clearFilter() {
    if (_filter == null) return;
    setState(() => _filter = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<BarbershopProvider>();
    var entries = p.historyEntriesNewestFirst;
    if (_filter != null) {
      final d = _filter!;
      entries = entries.where((e) {
        final t = e.at;
        return t.year == d.year && t.month == d.month && t.day == d.day;
      }).toList();
    }
    final totalCuts = entries
        .where((e) => e.type == 'cut')
        .fold<int>(0, (sum, e) => sum + (e.cutCount ?? 0));
    final totalAdvance = entries
        .where((e) => e.type == 'advance')
        .fold<double>(0, (sum, e) => sum + (e.amount ?? 0));
    final groupedItems = <_HistoryListItem>[];
    DateTime? lastDay;
    for (final e in entries) {
      final day = DateTime(e.at.year, e.at.month, e.at.day);
      if (lastDay == null ||
          day.year != lastDay.year ||
          day.month != lastDay.month ||
          day.day != lastDay.day) {
        groupedItems.add(_HistoryListItem.header(day));
        lastDay = day;
      }
      groupedItems.add(_HistoryListItem.entry(e));
    }
    return Column(
      children: [
        if (_filter != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.border.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  color: AppColors.textPrimary,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  'Showing: ${DateFormat('MMMM d, yyyy').format(_filter!)}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _SummaryTile(
                  label: 'Total Cuts',
                  value: '$totalCuts',
                  icon: Icons.content_cut_rounded,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryTile(
                  label: 'Cash Advance',
                  value: formatPhp(totalAdvance, fractionDigits: 0),
                  icon: Icons.money_off_csred_outlined,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: p.isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : entries.isEmpty
                  ? EmptyState(
                      icon: Icons.history_rounded,
                      title: 'No activity',
                      subtitle: _filter != null ? 'Try another day' : 'Record cuts in Cuts',
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: p.load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: groupedItems.length,
                        itemBuilder: (_, i) {
                          final item = groupedItems[i];
                          if (item.headerDate != null) {
                            return Padding(
                              padding: EdgeInsets.only(
                                top: i == 0 ? 0 : 12,
                                bottom: 8,
                              ),
                              child: Text(
                                DateFormat('MMMM d, yyyy').format(item.headerDate!),
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            );
                          }
                          final e = item.entry!;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                e.type == 'cut'
                                    ? '+${e.cutCount} cut (${(e.cutType ?? 'regular') == 'ot' ? 'OT' : 'Not OT'})  •  ${e.barberName}'
                                    : (e.note ?? 'Advance'),
                                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                DateFormat('MMMM d, y  •  h:mm a').format(e.at),
                                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              trailing: e.type == 'advance'
                                  ? Text(
                                      formatPhp(e.amount ?? 0, fractionDigits: 0),
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.error),
                                    )
                                  : Icon(Icons.content_cut_rounded, color: AppColors.primary.withValues(alpha: 0.5)),
                            ),
                          ));
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

class _HistoryListItem {
  final DateTime? headerDate;
  final BarberHistoryEntry? entry;

  const _HistoryListItem._({
    this.headerDate,
    this.entry,
  });

  factory _HistoryListItem.header(DateTime date) =>
      _HistoryListItem._(headerDate: date);

  factory _HistoryListItem.entry(BarberHistoryEntry value) =>
      _HistoryListItem._(entry: value);
}

class _SummaryTile extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
