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
import '../../widgets/product_image.dart';

class TopSellersScreen extends StatefulWidget {
  const TopSellersScreen({super.key});

  @override
  State<TopSellersScreen> createState() => _TopSellersScreenState();
}

class _TopSellersScreenState extends State<TopSellersScreen> {
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _selectedDay = DateTime(n.year, n.month, n.day);
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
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
        _selectedDay = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  String _thumbPath(String name, List<ProductModel> products) {
    for (final p in products) {
      if (p.name == name && p.imagePath.isNotEmpty) return p.imagePath;
    }
    return ProductImageCatalog.assetForDisplayName(name);
  }

  void _showProductSalesDetail(
    BuildContext context, {
    required String productName,
    required String thumbPath,
    required int unitsSold,
    required double Function(OrderItem item) unitProfitResolver,
  }) {
    final orders = context.read<OrderProvider>();
    final dayOrders = orders.ordersOnCalendarDay(_selectedDay);
    double totalSales = 0;
    double totalProfit = 0;
    double perUnitProfit = 0;
    int orderCount = 0;
    for (final order in dayOrders) {
      var foundInOrder = false;
      for (final item in order.items) {
        if (item.product.name.toLowerCase() != productName.toLowerCase()) {
          continue;
        }
        totalSales += item.subtotal;
        final unitProfit = unitProfitResolver(item);
        totalProfit += unitProfit * item.quantity;
        perUnitProfit = unitProfit;
        foundInOrder = true;
      }
      if (foundInOrder) orderCount++;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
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
            Row(
              children: [
                ProductThumbnail(
                  imagePath: thumbPath,
                  productNameForAssetFallback: productName,
                  size: 54,
                  borderRadius: 10,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        productName,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        DateFormat('MMMM d, yyyy').format(_selectedDay),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                children: [
                  _DetailRow(
                    label: 'Total units sold',
                    value: '$unitsSold',
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Total sales',
                    value: formatPhp(totalSales),
                    valueColor: AppColors.primary,
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Profit per unit',
                    value: formatPhp(perUnitProfit),
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Total profit',
                    value: formatPhp(totalProfit),
                    valueColor: AppColors.success,
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Orders containing product',
                    value: '$orderCount',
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
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderProvider>();
    final inventory = context.watch<InventoryProvider>();
    final profitByProductId = <String, double>{
      for (final p in inventory.products) p.id: p.profit,
    };
    final profitByProductName = <String, double>{
      for (final p in inventory.products) p.name.trim().toLowerCase(): p.profit,
    };

    double effectiveProfitForItem(OrderItem item) {
      final fromSnapshot = item.product.profit;
      if (fromSnapshot > 0) return fromSnapshot;
      final byId = profitByProductId[item.product.id];
      if (byId != null && byId > 0) return byId;
      final byName = profitByProductName[item.product.name.trim().toLowerCase()];
      if (byName != null && byName > 0) return byName;
      return fromSnapshot;
    }

    final ranked = orders.getMostSoldProductsForDay(_selectedDay);
    final totalSold = ranked.fold<int>(0, (sum, item) => sum + item.value);
    final totalProfit = orders
        .ordersOnCalendarDay(_selectedDay)
        .fold<double>(
          0,
          (sum, order) =>
              sum +
              order.items.fold<double>(
                0,
                (s, item) => s + (effectiveProfitForItem(item) * item.quantity),
              ),
        );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Top Sellers',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today_rounded),
            tooltip: 'Filter by day',
            onPressed: _pickDay,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.border.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    size: 19,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      DateFormat('EEEE, MMMM d, yyyy').format(_selectedDay),
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _pickDay,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Change',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryLight, AppColors.primary],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.shopping_bag_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Total Sold',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$totalSold',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF34D399), Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.trending_up_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Total Profit',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                  ),
                  Text(
                    formatPhp(totalProfit),
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ranked.isEmpty
                ? const EmptyState(
                    icon: Icons.emoji_events_outlined,
                    title: 'No sales this day',
                    subtitle:
                        'Pick another date, or record orders for this day.',
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: orders.loadOrders,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: ranked.length,
                      itemBuilder: (_, i) {
                        final rank = i + 1;
                        final item = ranked[i];
                        final thumbPath = _thumbPath(
                          item.key,
                          inventory.products,
                        );
                        final rankBg = rank == 1
                            ? const Color(0xFFFFD700).withOpacity(0.2)
                            : rank == 2
                            ? const Color(0xFFC0C0C0).withOpacity(0.2)
                            : rank == 3
                            ? const Color(0xFFCD7F32).withOpacity(0.2)
                            : AppColors.lightGray;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            onTap: () => _showProductSalesDetail(
                              context,
                              productName: item.key,
                              thumbPath: thumbPath,
                              unitsSold: item.value,
                              unitProfitResolver: effectiveProfitForItem,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '#$rank',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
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
                                    productNameForAssetFallback: item.key,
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
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${item.value} sold',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
