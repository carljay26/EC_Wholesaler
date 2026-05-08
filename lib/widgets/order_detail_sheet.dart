import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/pos_printer_service.dart';
import '../utils/app_theme.dart';
import '../utils/currency_format.dart';
import '../views/main_shell.dart';
import '../views/ordering/ordering_screen.dart';
import 'product_image.dart';

/// Shared order detail UI (used from History, Home, Recent Activity).
Future<void> showOrderDetailBottomSheet(
  BuildContext context,
  OrderModel order,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scroll) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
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
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.id,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        DateFormat(
                          'MMMM d, yyyy  h:mm a',
                        ).format(order.createdAt),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      order.status,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Items Ordered',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          ProductThumbnail(
                            imagePath: item.product.imagePath,
                            productNameForAssetFallback: item.product.name,
                            size: 40,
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
                                ),
                                Text(
                                  '${formatPhp(item.product.price)} × ${item.quantity}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  _DetailRow(
                    'Total Amount',
                    formatPhp(order.totalAmount),
                    bold: true,
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    'Cash Received',
                    formatPhp(order.cashReceived),
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    'Change',
                    formatPhp(order.change),
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.print_rounded, size: 18),
                    label: Text(
                      'Print Receipt',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () {
                      final orgId = context.read<AuthProvider>().orgId;
                      PosPrinterService.printOrderReceipt(
                        order,
                        orgId: orgId,
                      ).then((err) {
                        if (!ctx.mounted) return;
                        final messenger = ScaffoldMessenger.of(ctx);
                        if (err != null) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(err),
                              duration: const Duration(milliseconds: 2200),
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Receipt printed'),
                              backgroundColor: AppColors.success,
                              duration: Duration(milliseconds: 900),
                            ),
                          );
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: Text(
                      'View full receipt',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final receiptResult = await Navigator.push<bool>(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => ReceiptScreen(
                            order: order,
                            autoPrintOnOpen: false,
                          ),
                        ),
                      );
                      if (!ctx.mounted) return;
                      if (receiptResult == true) {
                        MainShellState.maybeOf(ctx)?.goToOrderingProductsTab();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  final Color? color;
  const _DetailRow(this.label, this.value, {this.bold = false, this.color});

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
            fontSize: bold ? 16 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: color ?? (bold ? AppColors.primary : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
