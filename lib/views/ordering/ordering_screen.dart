// lib/views/ordering/ordering_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/app_theme.dart';
import '../../utils/currency_format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/product_image.dart';
import '../../services/pos_printer_service.dart';
import '../main_shell.dart';
import '../home/barbershop_record_screen.dart';

class OrderingScreen extends StatefulWidget {
  const OrderingScreen({super.key});
  @override
  OrderingScreenState createState() => OrderingScreenState();
}

class OrderingScreenState extends State<OrderingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final TextEditingController _searchCtrl = TextEditingController();
  String _cat = 'All';
  String _searchQuery = '';
  bool _productsGridLayout = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _searchCtrl.addListener(() {
      final next = _searchCtrl.text;
      if (next == _searchQuery) return;
      setState(() => _searchQuery = next);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  /// After a receipt, land on Products (first tab) for a new order.
  void goToProductsTab() {
    if (_tabs.index != 0) {
      _tabs.animateTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventoryProvider>();
    final order = context.watch<OrderProvider>();
    final cats = ['All', ...AppConstants.categories];
    final soldById = order.soldQuantityByProductId;
    final topSellerIds = order.topSellerProductIds();

    var products = _cat == 'All'
        ? List<ProductModel>.from(inv.products)
        : inv.products.where((p) => p.category == _cat).toList();

    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      products = products
          .where((p) => p.name.toLowerCase().contains(q))
          .toList();
    }

    products.sort((a, b) {
      final sa = soldById[a.id] ?? 0;
      final sb = soldById[b.id] ?? 0;
      if (sa != sb) return sb.compareTo(sa);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'New Order',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          ListenableBuilder(
            listenable: _tabs,
            builder: (context, _) {
              if (_tabs.index != 0) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Barber shop — add cuts',
                    onPressed: () {
                      final barber = context.read<BarbershopProvider>();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChangeNotifierProvider<BarbershopProvider>.value(
                            value: barber,
                            child: const BarbershopRecordScreen(initialTab: 2),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.content_cut_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    tooltip: _productsGridLayout ? 'List layout' : '2×2 grid',
                    onPressed: () => setState(
                      () => _productsGridLayout = !_productsGridLayout,
                    ),
                    icon: Icon(
                      _productsGridLayout
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          tabs: [
            const Tab(text: 'Products'),
            Tab(text: 'Cart (${order.cartItemCount})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          // Products Tab
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search products',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 14,
                      color: AppColors.textHint,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.lightGray,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppColors.textSecondary,
                      size: 22,
                    ),
                    suffixIcon: _searchQuery.trim().isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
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
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => CategoryChip(
                    label: cats[i],
                    selected: _cat == cats[i],
                    onTap: () => setState(() => _cat = cats[i]),
                    imageAssetPath: cats[i] == 'All'
                        ? null
                        : AppConstants.categoryImageAsset(cats[i]),
                  ),
                ),
              ),
              Expanded(
                child: products.isEmpty
                    ? EmptyState(
                        icon: Icons.inbox_outlined,
                        title: q.isNotEmpty ? 'No matches' : 'No Products',
                        subtitle: q.isNotEmpty
                            ? 'Try another search or category'
                            : 'Add products in Inventory tab',
                      )
                    : _productsGridLayout
                        ? GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 0.72,
                            ),
                            itemCount: products.length,
                            itemBuilder: (_, i) => _ProductOrderGridTile(
                              product: products[i],
                              showTopSeller:
                                  topSellerIds.contains(products[i].id),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: products.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) => _ProductOrderCard(
                              product: products[i],
                              showTopSeller:
                                  topSellerIds.contains(products[i].id),
                            ),
                          ),
              ),
            ],
          ),
          // Cart Tab
          order.cart.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Cart is Empty',
                  subtitle: 'Add products from the Products tab',
                  actionLabel: 'Browse Products',
                  onAction: () => _tabs.animateTo(0),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: order.cart.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) =>
                            _CartItemCard(item: order.cart[i]),
                      ),
                    ),
                    // Total bar
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: const Border(
                          top: BorderSide(color: AppColors.border),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 16,
                            offset: const Offset(0, -4),
                          ),
                        ],
                      ),
                      child: SafeArea(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Amount',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  formatPhp(order.cartTotal),
                                  style: GoogleFonts.poppins(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      order.clearCart();
                                      _tabs.animateTo(0);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: AppColors.surface,
                                      surfaceTintColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      side: const BorderSide(
                                        color: AppColors.error,
                                      ),
                                      foregroundColor: AppColors.error,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: Text(
                                      'Clear',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    onPressed: () =>
                                        _showPaymentSheet(context, order),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: Text(
                                      'Proceed to Payment',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  void _showPaymentSheet(BuildContext ctx, OrderProvider order) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentSheet(hostContext: ctx, order: order),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  final BuildContext hostContext;
  final OrderProvider order;

  const _PaymentSheet({
    required this.hostContext,
    required this.order,
  });

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _cashCtrl = TextEditingController();
  final _cashFocus = FocusNode();
  double _cash = 0;
  bool _busy = false;
  bool? _cashReadOnly = true;

  OrderProvider get order => widget.order;

  @override
  void dispose() {
    _cashCtrl.dispose();
    _cashFocus.dispose();
    super.dispose();
  }

  Future<void> _confirmPayment() async {
    if (_cash < order.cartTotal || _busy) return;
    setState(() => _busy = true);
    final host = widget.hostContext;
    try {
      final placedOrder = await order.placeOrder(_cash);
      final shouldAutoPrint = await PosPrinterService.shouldAutoPrintOrder(
        placedOrder,
      );
      if (!mounted) return;
      Navigator.pop(context);
      if (!host.mounted) return;
      await host.read<InventoryProvider>().loadProducts();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!host.mounted) return;
        Navigator.of(host)
            .push<bool>(
          PageRouteBuilder<bool>(
            fullscreenDialog: true,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: const Duration(milliseconds: 200),
            pageBuilder: (_, __, ___) => ReceiptScreen(
              order: placedOrder,
              autoPrintOnOpen: shouldAutoPrint,
            ),
          ),
        )
            .then((receiptResult) {
          if (!host.mounted) return;
          if (receiptResult == true) {
            MainShellState.maybeOf(host)?.goToOrderingProductsTab();
          }
        });
      });
    } catch (e) {
      if (mounted && host.mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(host).showSnackBar(
          SnackBar(
            content: Text('Could not complete order: $e'),
            backgroundColor: AppColors.error,
            duration: const Duration(milliseconds: 2400),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Payment',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lightGray,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  ...order.cart.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${item.product.name} x${item.quantity}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            formatPhp(item.subtotal),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        formatPhp(order.cartTotal),
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Cash Received',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _cashCtrl,
              focusNode: _cashFocus,
              readOnly: _cashReadOnly ?? true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                prefixText: 'PHP ',
                prefixStyle: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                hintText: NumberFormat('#,##0.00').format(order.cartTotal),
                hintStyle: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHint,
                ),
                suffixIcon: _cashCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear amount',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() {
                            _cashCtrl.clear();
                            _cash = 0;
                            _cashReadOnly = false;
                          });
                          _cashFocus.requestFocus();
                        },
                      ),
                filled: true,
                fillColor: AppColors.lightGray,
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
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 2,
                  ),
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
              onTap: () {
                if (!(_cashReadOnly ?? true)) return;
                setState(() {
                  _cash = order.cartTotal;
                  _cashCtrl.text =
                      NumberFormat('0.00').format(order.cartTotal);
                  _cashReadOnly = false;
                });
                _cashCtrl.selection =
                    TextSelection.collapsed(offset: _cashCtrl.text.length);
                _cashFocus.requestFocus();
              },
              onChanged: (v) {
                if (_cashReadOnly ?? true) return;
                setState(() => _cash = double.tryParse(v) ?? 0);
              },
            ),
            if (_cash >= order.cartTotal && _cash > 0) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Change',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    formatPhp(_cash - order.cartTotal),
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Confirm Payment',
              icon: Icons.check_circle_rounded,
              isLoading: _busy,
              onPressed: (_cash < order.cartTotal || _busy)
                  ? null
                  : () {
                      _confirmPayment();
                    },
              color: _cash >= order.cartTotal
                  ? AppColors.success
                  : AppColors.mediumGray,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

void _showAddToCartDialog(
  BuildContext context,
  ProductModel product,
  OrderProvider order,
) {
  final catColor =
      AppConstants.categoryColors[product.category] ?? AppColors.primary;
  int qty = 1;
  final ctrl = TextEditingController(text: '1');
  final focusNode = FocusNode();

  showDialog(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setModalState) {
        void setQty(int next) {
          final clamped = next.clamp(1, product.stock);
          setModalState(() {
            qty = clamped;
            ctrl.text = '$clamped';
            ctrl.selection =
                TextSelection.collapsed(offset: ctrl.text.length);
          });
        }

        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: ProductThumbnail(
                  imagePath: product.imagePath,
                  productNameForAssetFallback: product.name,
                  size: 112,
                  borderRadius: 16,
                  placeholderBackground: catColor.withValues(alpha: 0.12),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                product.name,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Stock: ${product.stock}',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Decrement button
                  _DialogQtyBtn(
                    icon: Icons.remove,
                    enabled: qty > 1,
                    onTap: () => setQty(qty - 1),
                  ),
                  const SizedBox(width: 8),
                  // Tappable number — tap to type directly
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: ctrl,
                      focusNode: focusNode,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.lightGray,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                      onChanged: (v) {
                        final parsed = int.tryParse(v);
                        if (parsed != null && parsed > 0) {
                          setModalState(() =>
                              qty = parsed.clamp(1, product.stock));
                        }
                      },
                      onSubmitted: (v) {
                        final parsed = int.tryParse(v);
                        if (parsed != null) setQty(parsed);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Increment button
                  _DialogQtyBtn(
                    icon: Icons.add,
                    enabled: qty < product.stock,
                    onTap: () => setQty(qty + 1),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(color: AppColors.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final finalQty = qty.clamp(1, product.stock);
                if (finalQty > 0) {
                  order.addToCart(product, finalQty);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${product.name} added to cart'),
                      backgroundColor: AppColors.success,
                      duration: const Duration(milliseconds: 900),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: Text(
                'Add to Cart',
                style: GoogleFonts.poppins(color: Colors.white),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _DialogQtyBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _DialogQtyBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: enabled ? AppColors.primary : AppColors.lightGray,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          size: 22,
          color: enabled ? Colors.white : AppColors.textHint,
        ),
      ),
    );
  }
}

class _TopSellerBanner extends StatelessWidget {
  const _TopSellerBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFB74D), Color(0xFFFF8F00)],
        ),
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        'Top Seller',
        style: GoogleFonts.poppins(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          height: 1,
        ),
      ),
    );
  }
}

class _ProductOrderGridTile extends StatelessWidget {
  final ProductModel product;
  final bool showTopSeller;

  const _ProductOrderGridTile({
    required this.product,
    required this.showTopSeller,
  });

  @override
  Widget build(BuildContext context) {
    final order = context.read<OrderProvider>();
    final catColor =
        AppConstants.categoryColors[product.category] ?? AppColors.primary;
    final isLowStock = product.stock < 10 && product.stock > 0;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 68,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  ProductThumbnail(
                    imagePath: product.imagePath,
                    productNameForAssetFallback: product.name,
                    size: 64,
                    borderRadius: 12,
                    placeholderBackground: catColor.withOpacity(0.1),
                  ),
                  if (showTopSeller)
                    const Positioned(
                      top: 0,
                      right: 0,
                      child: _TopSellerBanner(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              product.name,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              formatPhp(product.price),
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              'Stock ${product.stock}',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: isLowStock ? AppColors.error : AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const Spacer(),
            if (product.stock == 0)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Out of Stock',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              SizedBox(
                height: 36,
                child: ElevatedButton(
                  onPressed: () =>
                      _showAddToCartDialog(context, product, order),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Icon(Icons.add_rounded, size: 22),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductOrderCard extends StatelessWidget {
  final ProductModel product;
  final bool showTopSeller;

  const _ProductOrderCard({
    required this.product,
    required this.showTopSeller,
  });

  @override
  Widget build(BuildContext context) {
    final order = context.read<OrderProvider>();
    final catColor =
        AppConstants.categoryColors[product.category] ?? AppColors.primary;
    final isLowStock = product.stock < 10;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ProductThumbnail(
                  imagePath: product.imagePath,
                  productNameForAssetFallback: product.name,
                  size: 56,
                  borderRadius: 12,
                  placeholderBackground: catColor.withOpacity(0.1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        children: [
                          Text(
                            formatPhp(product.price),
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Stock: ${product.stock}',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: isLowStock
                                  ? AppColors.error
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (product.stock == 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Out of Stock',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () =>
                        _showAddToCartDialog(context, product, order),
                    child: Container(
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
                  ),
              ],
            ),
          ),
          if (showTopSeller)
            const Positioned(
              top: 8,
              left: 8,
              child: _TopSellerBanner(),
            ),
        ],
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  final OrderItem item;
  const _CartItemCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final order = context.read<OrderProvider>();
    return AppCard(
      child: Row(
        children: [
          ProductThumbnail(
            imagePath: item.product.imagePath,
            productNameForAssetFallback: item.product.name,
            size: 48,
            borderRadius: 10,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${formatPhp(item.product.price)} each',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Qty controls
          Row(
            children: [
              _QtyBtn(
                icon: Icons.remove,
                onTap: () =>
                    order.updateCartQty(item.product.id, item.quantity - 1),
              ),
              Container(
                width: 36,
                alignment: Alignment.center,
                child: Text(
                  '${item.quantity}',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _QtyBtn(
                icon: Icons.add,
                onTap: () =>
                    order.updateCartQty(item.product.id, item.quantity + 1),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Text(
            formatPhp(item.subtotal),
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.lightGray,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 16, color: AppColors.textPrimary),
      ),
    );
  }
}

// ─── Receipt Screen ──────────────────────────────────────────────────────────
class ReceiptScreen extends StatefulWidget {
  final OrderModel order;
  final bool autoPrintOnOpen;

  const ReceiptScreen({
    super.key,
    required this.order,
    this.autoPrintOnOpen = false,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  OrderModel get order => widget.order;
  bool _isPrinting = false;
  bool _didAutoPrint = false;

  @override
  void initState() {
    super.initState();
    PosPrinterService.prefetchSavedPrinter();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final shouldAutoPrint = widget.autoPrintOnOpen;
      if (!mounted || _didAutoPrint || !shouldAutoPrint) return;
      _didAutoPrint = true;
      _printBluetooth(isAuto: true);
    });
  }

  Future<void> _printBluetooth({bool isAuto = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    if (_isPrinting) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Please wait, printing is still in progress.'),
          backgroundColor: AppColors.warning,
          duration: Duration(milliseconds: 1600),
        ),
      );
      return;
    }
    setState(() => _isPrinting = true);
    try {
      final orgId = context.read<AuthProvider>().orgId;
      final err = await PosPrinterService.printOrderReceipt(
        order,
        orgId: orgId,
      );
      if (!mounted) return;
      if (err != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(err),
            duration: const Duration(milliseconds: 2200),
          ),
        );
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isAuto
                ? 'Receipt is printing automatically.'
                : 'Receipt sent to printer',
          ),
          backgroundColor: AppColors.success,
          duration: const Duration(milliseconds: 1100),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Receipt',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Receipt card
            Center(
              child: Container(
                width: 280,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      'EC Wholesaler',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'Inventory & Ordering System',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat(
                        'MMMM d, yyyy  h:mm a',
                      ).format(order.createdAt),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Divider(height: 24, color: AppColors.border),
                    // Order ID
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Order #',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          order.id,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 24, color: AppColors.border),
                    // Items
                    ...order.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ProductThumbnail(
                              imagePath: item.product.imagePath,
                              productNameForAssetFallback: item.product.name,
                              size: 36,
                              borderRadius: 8,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.product.name,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${item.quantity} x ${formatPhp(item.product.price)}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatPhp(item.subtotal),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 24, color: AppColors.border),
                    // Totals
                    _ReceiptRow(
                      'Total',
                      formatPhp(order.totalAmount),
                      bold: true,
                    ),
                    const SizedBox(height: 4),
                    _ReceiptRow(
                      'Cash',
                      formatPhp(order.cashReceived),
                    ),
                    const SizedBox(height: 4),
                    _ReceiptRow(
                      'Change',
                      formatPhp(order.change),
                      color: AppColors.success,
                    ),
                    Divider(height: 24, color: AppColors.border),
                    Text(
                      'Thank you for your purchase!',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Please come again',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.textHint,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Dashed border effect
                    Row(
                      children: List.generate(
                        14,
                        (i) => Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            height: 1,
                            color: i.isEven
                                ? AppColors.border
                                : Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '*** Customer Copy ***',
                      style: GoogleFonts.poppins(
                        fontSize: 9,
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Print button
            PrimaryButton(
              label: _isPrinting ? 'Printing...' : 'Print Receipt',
              icon: Icons.print_rounded,
              onPressed: () => _printBluetooth(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                label: Text(
                  'New Order',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                style: ButtonStyle(
                  backgroundColor:
                      WidgetStateProperty.all<Color>(Colors.white),
                  foregroundColor:
                      WidgetStateProperty.all<Color>(AppColors.primary),
                  surfaceTintColor:
                      WidgetStateProperty.all<Color>(Colors.transparent),
                  shadowColor:
                      WidgetStateProperty.all<Color>(Colors.transparent),
                  elevation: WidgetStateProperty.all<double>(0),
                  side: WidgetStateProperty.all(
                    const BorderSide(color: AppColors.primary),
                  ),
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.pressed)) {
                      return AppColors.primary.withValues(alpha: 0.12);
                    }
                    return Colors.transparent;
                  }),
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  padding: WidgetStateProperty.all(
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  final Color? color;
  const _ReceiptRow(this.label, this.value, {this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: color ?? AppColors.textPrimary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: bold ? 15 : 12,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: color ?? (bold ? AppColors.primary : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
