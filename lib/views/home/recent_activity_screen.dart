import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/app_theme.dart';
import '../../utils/currency_format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/order_detail_sheet.dart';

enum _ActivityKind { order, productAdded, productUpdated }

class _ActivityRow {
  _ActivityRow({
    required this.kind,
    required this.at,
    this.order,
    this.product,
    required this.title,
    required this.subtitle,
  });

  final _ActivityKind kind;
  final DateTime at;
  final OrderModel? order;
  final ProductModel? product;
  final String title;
  final String subtitle;
}

bool _sameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

List<_ActivityRow> _buildActivityRows(
  List<OrderModel> orders,
  List<ProductModel> products,
  DateTime? filterDay,
) {
  final rows = <_ActivityRow>[];

  for (final order in orders) {
    if (filterDay != null && !_sameLocalDay(order.createdAt, filterDay)) {
      continue;
    }
    rows.add(
      _ActivityRow(
        kind: _ActivityKind.order,
        at: order.createdAt,
        order: order,
        title: 'Order placed',
        subtitle: order.id,
      ),
    );
  }

  if (filterDay != null) {
    for (final p in products) {
      if (!_sameLocalDay(p.updatedAt, filterDay)) continue;

      final createdHere = _sameLocalDay(p.createdAt, filterDay);
      final freshCreate =
          p.updatedAt.difference(p.createdAt).inSeconds.abs() < 5;

      if (createdHere && freshCreate) {
        rows.add(
          _ActivityRow(
            kind: _ActivityKind.productAdded,
            at: p.createdAt,
            product: p,
            title: 'Product added',
            subtitle: p.name,
          ),
        );
      } else {
        rows.add(
          _ActivityRow(
            kind: _ActivityKind.productUpdated,
            at: p.updatedAt,
            product: p,
            title: 'Inventory updated',
            subtitle:
                '${p.name} · Stock ${p.stock} · ${formatPhp(p.price)}',
          ),
        );
      }
    }
  }

  rows.sort((a, b) => b.at.compareTo(a.at));
  return rows;
}

class RecentActivityScreen extends StatefulWidget {
  const RecentActivityScreen({super.key});

  @override
  State<RecentActivityScreen> createState() => _RecentActivityScreenState();
}

class _RecentActivityScreenState extends State<RecentActivityScreen> {
  /// `null` = all days (orders only). Set = orders + inventory events that day.
  DateTime? _filterDay;

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDay ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _filterDay = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>();
    final inventory = context.watch<InventoryProvider>();
    final rows = _buildActivityRows(
      orders.orders,
      inventory.products,
      _filterDay,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Recent Activity',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _filterDay != null
                  ? Icons.calendar_today_rounded
                  : Icons.calendar_today_outlined,
              color: _filterDay != null
                  ? AppColors.primary
                  : AppColors.textPrimary,
            ),
            tooltip: 'Filter by day',
            onPressed: _pickDay,
          ),
          if (_filterDay != null)
            IconButton(
              icon: const Icon(Icons.filter_alt_off_rounded),
              tooltip: 'Show all days',
              onPressed: () => setState(() => _filterDay = null),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_filterDay != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.border.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DateFormat('MMMM d, yyyy').format(_filterDay!),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'Orders + inventory',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                'All orders · Use the calendar to see inventory changes for one day.',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: orders.isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : rows.isEmpty
                ? EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No activity',
                    subtitle: _filterDay != null
                        ? 'Nothing recorded for this date.'
                        : 'Orders and updates will show up here.',
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () async {
                      await orders.loadOrders();
                      await inventory.loadProducts();
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = rows[i];
                        return _ActivityTile(row: r);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.row});

  final _ActivityRow row;

  @override
  Widget build(BuildContext context) {
    final isOrder = row.kind == _ActivityKind.order;
    final icon = switch (row.kind) {
      _ActivityKind.order => Icons.receipt_long_rounded,
      _ActivityKind.productAdded => Icons.add_box_outlined,
      _ActivityKind.productUpdated => Icons.inventory_2_outlined,
    };
    final color = switch (row.kind) {
      _ActivityKind.order => AppColors.success,
      _ActivityKind.productAdded => AppColors.info,
      _ActivityKind.productUpdated => AppColors.warning,
    };

    return AppCard(
      onTap: isOrder && row.order != null
          ? () => showOrderDetailBottomSheet(context, row.order!)
          : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOrder ? row.order!.id : row.subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: isOrder ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (isOrder) ...[
                  const SizedBox(height: 2),
                  Text(
                    formatPhp(row.order!.totalAmount),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  DateFormat('MMM d, yyyy · h:mm a').format(row.at),
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: AppColors.textHint,
                  ),
                ),
              ],
            ),
          ),
          if (isOrder)
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textHint,
              size: 22,
            ),
        ],
      ),
    );
  }
}
