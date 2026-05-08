import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pos_printer_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/product_image.dart';

class ProductAutoPrintScreen extends StatefulWidget {
  const ProductAutoPrintScreen({super.key});

  @override
  State<ProductAutoPrintScreen> createState() => _ProductAutoPrintScreenState();
}

class _ProductAutoPrintScreenState extends State<ProductAutoPrintScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  Set<String> _selectedProductIds = <String>{};
  Set<String> _savedProductIds = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final inv = context.read<InventoryProvider>();
    if (inv.products.isEmpty) {
      await inv.loadProducts();
    }
    final selected = await PosPrinterService.loadAutoPrintProductIds();
    if (!mounted) return;
    setState(() {
      _selectedProductIds = selected;
      _savedProductIds = {...selected};
      _loading = false;
    });
  }

  bool get _hasUnsavedChanges {
    if (_selectedProductIds.length != _savedProductIds.length) return true;
    return !_selectedProductIds.containsAll(_savedProductIds);
  }

  Future<void> _save() async {
    if (!_editing) return;
    final ok = await _showSaveConfirmation();
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await PosPrinterService.saveAutoPrintProductIds(_selectedProductIds);
      if (!mounted) return;
      setState(() {
        _editing = false;
        _savedProductIds = {..._selectedProductIds};
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Auto-print product list saved'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool?> _showSaveConfirmation() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Save changes?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'This will update the products used for automatic print on Confirm Payment.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Save', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDiscardIfNeeded() async {
    if (!_editing || !_hasUnsavedChanges) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Discard unsaved changes?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'You have unsaved changes in product auto-print list.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Stay', style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: Text('Discard', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventoryProvider>();
    final products = List<ProductModel>.from(inv.products)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final allSelected = products.isNotEmpty &&
        products.every((p) => _selectedProductIds.contains(p.id));

    return PopScope(
      canPop: !_editing || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldLeave = await _confirmDiscardIfNeeded();
        if (!mounted || !shouldLeave) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
        title: Text(
          'List of the Product',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: (_loading || _saving)
                ? null
                : () {
                    if (_editing) {
                      _save();
                    } else {
                      setState(() => _editing = true);
                    }
                  },
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _editing ? 'Save' : 'Edit',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
          ),
        ],
      ),
        body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: AppCard(
                    onTap: !_editing
                        ? null
                        : () {
                      setState(() {
                        if (allSelected) {
                          _selectedProductIds.clear();
                        } else {
                          _selectedProductIds = products.map((p) => p.id).toSet();
                        }
                      });
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select all',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${_selectedProductIds.length}/${products.length} selected',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Checkbox(
                          value: allSelected,
                          onChanged: !_editing
                              ? null
                              : (v) {
                            setState(() {
                              if (v == true) {
                                _selectedProductIds =
                                    products.map((p) => p.id).toSet();
                              } else {
                                _selectedProductIds.clear();
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: products.isEmpty
                      ? const EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No products',
                          subtitle: 'Add products in Inventory first',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: products.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final p = products[i];
                            final checked = _selectedProductIds.contains(p.id);
                            return AppCard(
                              onTap: !_editing
                                  ? null
                                  : () {
                                setState(() {
                                  if (checked) {
                                    _selectedProductIds.remove(p.id);
                                  } else {
                                    _selectedProductIds.add(p.id);
                                  }
                                });
                              },
                              child: Row(
                                children: [
                                  ProductThumbnail(
                                    imagePath: p.imagePath,
                                    productNameForAssetFallback: p.name,
                                    size: 46,
                                    borderRadius: 10,
                                    placeholderBackground:
                                        AppColors.primary.withValues(alpha: 0.12),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          p.category,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    value: checked,
                                    onChanged: !_editing
                                        ? null
                                        : (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selectedProductIds.add(p.id);
                                        } else {
                                          _selectedProductIds.remove(p.id);
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      ),
    );
  }
}
