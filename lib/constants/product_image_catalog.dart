// lib/constants/product_image_catalog.dart

/// Bundled product images (replace placeholders in assets folder as needed).
class ProductImageCatalog {
  ProductImageCatalog._();

  static const String logoPath = 'assets/images/logo/EC_Wholesaler.png';

  static const String _dir = 'assets/images/product_images/';

  /// Bundled presets — product form grid (e.g. 4 columns: 4 + 4 + 4).
  static const List<String> productFiles = [
    'Cobra.png',
    'Coke.png',
    'C2.png',
    'JR.png',
    'OKLaki.png',
    'RC.png',
    'RedHorse.png',
    'SMA.png',
    'SMB.png',
    'SML.png',
    'Sting.png',
    'ZestO.png',
    'Gasoline.jpg',
    'Water.png',
    'Cigarettes.png',
  ];

  static int get productCount => productFiles.length;

  static String assetPath(String fileName) => '$_dir$fileName';

  static List<String> get allProductAssetPaths =>
      productFiles.map(assetPath).toList();

  static String pathAtIndex(int index) {
    if (index < 0 || index >= productFiles.length) {
      return assetPath(productFiles.first);
    }
    return assetPath(productFiles[index]);
  }

  /// Best-effort image when inventory has no matching product (e.g. Top Sellers).
  static String? guessAssetForProductName(String name) {
    final n = name.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final Map<String, String> keys = {
      'cobra': 'Cobra.png',
      'coke': 'Coke.png',
      'coca': 'Coke.png',
      'cocacola': 'Coke.png',
      'jr': 'JR.png',
      'oklaki': 'OKLaki.png',
      'rc': 'RC.png',
      'royal': 'RC.png',
      'redhorse': 'RedHorse.png',
      'redhorsebeer': 'RedHorse.png',
      'sma': 'SMA.png',
      'smb': 'SMB.png',
      'sanmiguel': 'SMB.png',
      'sanmiguelpale': 'SMB.png',
      'palepilsen': 'SMB.png',
      'pilsen': 'SMB.png',
      'sml': 'SML.png',
      'smlight': 'SML.png',
      'lightbeer': 'SML.png',
      'sting': 'Sting.png',
      'zesto': 'ZestO.png',
      'zest': 'ZestO.png',
      'zest-o': 'ZestO.png',
      'gasoline': 'Gasoline.jpg',
      'gas': 'Gasoline.jpg',
      'petrol': 'Gasoline.jpg',
      'diesel': 'Gasoline.jpg',
      'fuel': 'Gasoline.jpg',
      'unleaded': 'Gasoline.jpg',
      'premiumgas': 'Gasoline.jpg',
      'ron': 'Gasoline.jpg',
      'c2': 'C2.png',
      'water': 'Water.png',
      'mineral': 'Water.png',
      'cigarette': 'Cigarettes.png',
      'cigarettes': 'Cigarettes.png',
      'smoke': 'Cigarettes.png',
    };
    for (final e in keys.entries) {
      if (n.contains(e.key)) return assetPath(e.value);
    }
    return null;
  }

  /// Picks a bundled asset for UI when [imagePath] is empty (stable per name).
  static String assetForDisplayName(String name) {
    return guessAssetForProductName(name) ??
        pathAtIndex(name.hashCode.abs() % productCount);
  }
}
