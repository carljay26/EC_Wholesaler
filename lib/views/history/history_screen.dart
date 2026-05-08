// lib/views/history/history_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/app_theme.dart';
import '../../utils/currency_format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/order_detail_sheet.dart';
import '../main_shell.dart';
import '../ordering/ordering_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>();
    final visibleOrders = orders.filteredOrders;
    final groupedItems = <_OrderHistoryListItem>[];
    DateTime? lastDay;
    for (final order in visibleOrders) {
      final day = DateTime(
        order.createdAt.year,
        order.createdAt.month,
        order.createdAt.day,
      );
      if (lastDay == null ||
          day.year != lastDay.year ||
          day.month != lastDay.month ||
          day.day != lastDay.day) {
        groupedItems.add(_OrderHistoryListItem.header(day));
        lastDay = day;
      }
      groupedItems.add(_OrderHistoryListItem.order(order));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        title: Text(
          'Order History',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(
              orders.filterDate != null
                  ? Icons.filter_alt_rounded
                  : Icons.filter_alt_outlined,
              color: orders.filterDate != null
                  ? AppColors.primary
                  : AppColors.textPrimary,
            ),
            onPressed: () => _showDatePicker(context, orders),
          ),
          if (orders.filterDate != null)
            IconButton(
              icon: const Icon(Icons.clear_rounded, color: AppColors.error),
              onPressed: () => orders.setFilterDate(null),
            ),
        ],
      ),
      body: Column(
        children: [
          if (orders.filterDate != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.border.withOpacity(0.2),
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
                    'Showing: ${DateFormat('MMMM d, yyyy').format(orders.filterDate!)}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          // Summary
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'Total Orders',
                    value: '${visibleOrders.length}',
                    icon: Icons.receipt_long_rounded,
                    color: AppColors.info,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryTile(
                    label: 'Revenue',
                    value:
                        formatPhp(
                          visibleOrders.fold(
                            0.0,
                            (s, o) => s + o.totalAmount,
                          ),
                          fractionDigits: 0,
                        ),
                    icon: Icons.monetization_on_rounded,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: orders.isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : visibleOrders.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No Orders Found',
                    subtitle: 'Orders will appear here after you place them',
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: orders.loadOrders,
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
                              DateFormat(
                                'MMMM d, yyyy',
                              ).format(item.headerDate!),
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _OrderCard(order: item.order!),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _showDatePicker(BuildContext ctx, OrderProvider orders) async {
    final picked = await showDatePicker(
      context: ctx,
      initialDate: orders.filterDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      builder: (_, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) orders.setFilterDate(picked);
  }
}

class _OrderHistoryListItem {
  final DateTime? headerDate;
  final OrderModel? order;

  const _OrderHistoryListItem._({
    this.headerDate,
    this.order,
  });

  factory _OrderHistoryListItem.header(DateTime date) =>
      _OrderHistoryListItem._(headerDate: date);

  factory _OrderHistoryListItem.order(OrderModel value) =>
      _OrderHistoryListItem._(order: value);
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
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final OrderModel order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => showOrderDetailBottomSheet(context, order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.id,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      DateFormat(
                        'MMM d, yyyy • h:mm a',
                      ).format(order.createdAt),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPhp(order.totalAmount),
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      order.status,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (order.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(color: AppColors.border),
            const SizedBox(height: 4),
            Text(
              order.items
                  .map((i) => '${i.product.name} (x${i.quantity})')
                  .join(' • '),
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(
                    Icons.visibility_rounded,
                    size: 14,
                    color: AppColors.info,
                  ),
                  label: Text(
                    'View Details',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.info,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onPressed: () => showOrderDetailBottomSheet(context, order),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  icon: const Icon(
                    Icons.undo_rounded,
                    size: 14,
                    color: AppColors.error,
                  ),
                  label: Text(
                    'Return',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onPressed: order.status == 'Returned'
                      ? null
                      : () => _confirmReturnOrder(context, order),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

}

Future<void> _confirmReturnOrder(BuildContext context, OrderModel order) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Return this order?',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      content: Text(
        'This will return all product stock and deduct this order from sales.',
        style: GoogleFonts.poppins(fontSize: 13),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancel', style: GoogleFonts.poppins()),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text('Return Order', style: GoogleFonts.poppins()),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final orders = context.read<OrderProvider>();
  try {
    await orders.returnOrder(order);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order returned and deleted. Stock has been restored.'),
        backgroundColor: AppColors.success,
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Failed to return order: $e'),
        backgroundColor: AppColors.error,
      ),
    );
  }
}
