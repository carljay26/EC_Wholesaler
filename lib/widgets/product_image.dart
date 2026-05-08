import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/product_catalog.dart';
import '../constants/product_image_catalog.dart';
import '../utils/app_theme.dart';

/// [imagePath]: `assets/...`, `https://...`, local file path, or legacy `catalog:N`.
///
/// When [imagePath] is empty, [productNameForAssetFallback] maps to a bundled
/// `assets/images/product_images/` presets (`.png` / `.jpg`) when lists need art.
class ProductThumbnail extends StatelessWidget {
  final String imagePath;
  final String? productNameForAssetFallback;
  final double size;
  final double borderRadius;
  final Color? placeholderBackground;

  const ProductThumbnail({
    super.key,
    required this.imagePath,
    this.productNameForAssetFallback,
    this.size = 56,
    this.borderRadius = 12,
    this.placeholderBackground,
  });

  @override
  Widget build(BuildContext context) {
    final bg = placeholderBackground ?? AppColors.lightGray;
    final effectivePath = imagePath.isNotEmpty
        ? imagePath
        : (productNameForAssetFallback != null &&
                  productNameForAssetFallback!.isNotEmpty
              ? ProductImageCatalog.assetForDisplayName(
                  productNameForAssetFallback!,
                )
              : '');
    if (effectivePath.isEmpty) {
      return _placeholder(bg);
    }
    final catalogSlot = parseCatalogSlot(effectivePath);
    if (catalogSlot != null) {
      return _catalogSlotTile(catalogSlot, bg);
    }
    if (effectivePath.startsWith('assets/')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          effectivePath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(bg),
        ),
      );
    }
    if (effectivePath.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          effectivePath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(bg),
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return SizedBox(
              width: size,
              height: size,
              child: Center(
                child: SizedBox(
                  width: size * 0.35,
                  height: size * 0.35,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            );
          },
        ),
      );
    }
    if (kIsWeb) {
      return _placeholder(bg);
    }
    final file = File(effectivePath);
    if (!file.existsSync()) {
      return _placeholder(bg);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(bg),
      ),
    );
  }

  Widget _placeholder(Color bg) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Icon(
        Icons.image_outlined,
        size: size * 0.45,
        color: AppColors.textHint,
      ),
    );
  }

  /// Placeholder until you add `assets/product_catalog/slot_N.png` to pubspec.
  Widget _catalogSlotTile(int slot, Color bg) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: Text(
            '$slot',
            style: GoogleFonts.poppins(
              fontSize: size * 0.28,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
