// lib/constants/product_catalog.dart
// Legacy catalog:… paths from older builds (still supported in ProductThumbnail).

const int kProductCatalogSlotCount = 20;

String productCatalogPath(int slotOneBased) =>
    'catalog:${slotOneBased.clamp(1, kProductCatalogSlotCount)}';

int? parseCatalogSlot(String imagePath) {
  if (!imagePath.startsWith('catalog:')) return null;
  return int.tryParse(imagePath.substring('catalog:'.length));
}
