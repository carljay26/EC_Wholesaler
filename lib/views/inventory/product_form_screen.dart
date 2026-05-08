// lib/views/inventory/product_form_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/org_firestore_service.dart';
import '../../services/product_image_storage.dart';
import '../../constants/product_image_catalog.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/product_image.dart';

class ProductFormScreen extends StatefulWidget {
  final ProductModel? product;
  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _profit = TextEditingController();
  final _stock = TextEditingController();
  final _qty = TextEditingController();

  String _category = AppConstants.categories.first;
  String _imagePath = '';
  bool _isLoading = false;

  bool get isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      _name.text = widget.product!.name;
      _price.text = widget.product!.price.toString();
      _profit.text = widget.product!.profit.toString();
      _stock.text = widget.product!.stock.toString();
      _qty.text = widget.product!.quantity.toString();
      _category = widget.product!.category;
      _imagePath = widget.product!.imagePath;
    } else {
      _profit.text = '0';
      _qty.text = '1';
      _stock.text = '0';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _profit.dispose();
    _stock.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _clearImage() async {
    final prev = _imagePath;
    if (prev.isNotEmpty &&
        !prev.startsWith('http') &&
        !prev.startsWith('catalog:') &&
        !prev.startsWith('assets/')) {
      await ProductImageStorage.deleteIfExists(prev);
    }
    setState(() => _imagePath = '');
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final inv = context.read<InventoryProvider>();
    final auth = context.read<AuthProvider>();
    final orgId = auth.orgId;
    if (orgId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final prevPath = isEditing ? widget.product!.imagePath : '';
    final newPath = _imagePath;
    final id = isEditing ? widget.product!.id : inv.newId();

    var imagePathFinal = newPath;
    if (newPath.startsWith('catalog:') ||
        newPath.startsWith('assets/')) {
      imagePathFinal = newPath;
    } else if (newPath.isNotEmpty && !newPath.startsWith('http')) {
      final url = await OrgFirestoreService.instance.uploadProductImage(
        orgId: orgId,
        productId: id,
        localPath: newPath,
      );
      if (url != null) {
        await ProductImageStorage.deleteIfExists(newPath);
        imagePathFinal = url;
      }
    }

    if (isEditing &&
        prevPath.isNotEmpty &&
        prevPath != imagePathFinal &&
        prevPath.startsWith('http')) {
      await OrgFirestoreService.instance.deleteProductImageIfRemote(prevPath);
    }
    if (isEditing &&
        prevPath.isNotEmpty &&
        prevPath != newPath &&
        !prevPath.startsWith('http') &&
        !prevPath.startsWith('assets/')) {
      await ProductImageStorage.deleteIfExists(prevPath);
    }

    final product = widget.product == null
        ? ProductModel(
            id: id,
            name: _name.text.trim(),
            category: _category,
            price: double.parse(_price.text),
            profit: double.parse(_profit.text),
            stock: int.parse(_stock.text),
            quantity: int.parse(_qty.text),
            imagePath: imagePathFinal,
          )
        : widget.product!.copyWith(
            name: _name.text.trim(),
            category: _category,
            price: double.parse(_price.text),
            profit: double.parse(_profit.text),
            stock: int.parse(_stock.text),
            quantity: int.parse(_qty.text),
            imagePath: imagePathFinal,
          );

    if (isEditing) {
      await inv.updateProduct(product);
    } else {
      await inv.addProduct(product);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isEditing ? 'Product updated!' : 'Product added!'),
        backgroundColor: AppColors.success,
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.pop(context);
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
          isEditing ? 'Edit Product' : 'Add Product',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: TextButton(
              onPressed: _isLoading ? null : _save,
              child: Text(
                'Save',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Product image',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_imagePath.isNotEmpty &&
                        !_imagePath.startsWith('catalog:') &&
                        !_imagePath.startsWith('assets/')) ...[
                      Row(
                        children: [
                          ProductThumbnail(
                            imagePath: _imagePath,
                            size: 56,
                            borderRadius: 10,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Current custom image. Pick a preset below to replace.',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.82,
                      children: List.generate(ProductImageCatalog.productCount, (
                        i,
                      ) {
                        final path = ProductImageCatalog.pathAtIndex(i);
                        final selected = _imagePath == path;
                        final short = ProductImageCatalog.productFiles[i]
                            .replaceAll(RegExp(r'\.(png|jpg|jpeg)$', caseSensitive: false), '');
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => setState(() => _imagePath = path),
                            borderRadius: BorderRadius.circular(10),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: AppColors.lightGray,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.border,
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: Image.asset(
                                          path,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          errorBuilder: (_, __, ___) =>
                                              const Center(
                                            child: Icon(Icons.broken_image),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      short,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    if (_imagePath.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _clearImage,
                          child: Text(
                            'Clear image',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.error,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  children: [
                    AppTextField(
                      label: 'Product Name',
                      hint: 'e.g. Coke 1.5L',
                      controller: _name,
                      validator: (v) => (v?.isEmpty ?? true)
                          ? 'Product name is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Category',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: _category,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.lightGray,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          items: AppConstants.categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Row(
                                    children: [
                                      Builder(
                                        builder: (_) {
                                          final catImg =
                                              AppConstants.categoryImageAsset(
                                            c,
                                          );
                                          if (catImg == null ||
                                              catImg.isEmpty) {
                                            return Icon(
                                              AppConstants.categoryIcon(c),
                                              size: 20,
                                              color:
                                                  AppConstants.categoryColors[
                                                      c] ??
                                                  AppColors.primary,
                                            );
                                          }
                                          return ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: Image.asset(
                                              catImg,
                                              width: 24,
                                              height: 24,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Icon(
                                                AppConstants.categoryIcon(c),
                                                size: 20,
                                                color: AppConstants
                                                        .categoryColors[c] ??
                                                    AppColors.primary,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        c,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _category = v);
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Price (PHP)',
                            hint: '0.00',
                            controller: _price,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) {
                              if (v?.isEmpty ?? true) {
                                return 'Required';
                              }
                              if (double.tryParse(v!) == null) {
                                return 'Invalid price';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'Profit / Unit',
                            hint: '0.00',
                            controller: _profit,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) {
                              if (v?.isEmpty ?? true) {
                                return 'Required';
                              }
                              final parsed = double.tryParse(v!);
                              if (parsed == null) {
                                return 'Invalid profit';
                              }
                              if (parsed < 0) {
                                return 'Must be >= 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'Stock',
                            hint: '0',
                            controller: _stock,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v?.isEmpty ?? true) {
                                return 'Required';
                              }
                              if (int.tryParse(v!) == null) {
                                return 'Invalid number';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Quantity per Unit',
                      hint: '1',
                      controller: _qty,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v?.isEmpty ?? true) {
                          return 'Required';
                        }
                        if (int.tryParse(v!) == null) {
                          return 'Invalid number';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: isEditing ? 'Update Product' : 'Add Product',
                onPressed: _save,
                isLoading: _isLoading,
                icon: isEditing ? Icons.save_rounded : Icons.add_rounded,
              ),
              if (isEditing) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    icon: const Icon(
                      Icons.delete_rounded,
                      color: AppColors.error,
                      size: 18,
                    ),
                    label: Text(
                      'Delete Product',
                      style: GoogleFonts.poppins(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      surfaceTintColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      side: const BorderSide(color: AppColors.error),
                      foregroundColor: AppColors.error,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      context.read<InventoryProvider>().deleteProduct(
                        widget.product!.id,
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
