// lib/providers/providers.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math' show min;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/notification_templates.dart';
import '../services/org_firestore_service.dart';
import '../services/push_notification_service.dart';
import '../services/product_image_storage.dart';

class AuthProvider extends ChangeNotifier {
  UserModel? _user;
  String? _orgId;
  bool _isLoading = false;
  bool _sessionLoading = true;
  String? _error;
  StreamSubscription<User?>? _authStateSub;

  UserModel? get user => _user;
  String? get orgId => _orgId;
  bool get isLoading => _isLoading;
  bool get sessionLoading => _sessionLoading;
  String? get error => _error;
  bool get isLoggedIn => _user != null && _orgId != null;

  final _fs = OrgFirestoreService.instance;

  // ── SharedPreferences keys ──────────────────────────────────────────────
  static const _kUserJson = 'session_user_json';
  static const _kOrgId = 'session_org_id';

  /// Persists the current user + orgId so the app can restore the session
  /// when Firestore is temporarily unreachable (slow network, brief offline).
  Future<void> _cacheSession(UserModel user, String orgId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{
        'id': user.id,
        ...user.toFirestoreMap(),
      };
      await prefs.setString(_kUserJson, jsonEncode(map));
      await prefs.setString(_kOrgId, orgId);
    } catch (_) {}
  }

  /// Loads the last successfully saved session from local storage.
  /// Returns true if a cached session was found and restored.
  Future<bool> _restoreCachedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kUserJson);
      final orgId = prefs.getString(_kOrgId);
      if (raw == null || orgId == null || orgId.isEmpty) return false;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final uid = map['id'] as String? ?? '';
      if (uid.isEmpty) return false;
      _user = userFromFirestore(map, uid);
      _orgId = orgId;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Clears the locally cached session (called on logout).
  Future<void> _clearCachedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kUserJson);
      await prefs.remove(_kOrgId);
    } catch (_) {}
  }
  // ────────────────────────────────────────────────────────────────────────

  AuthProvider() {
    _authStateSub =
        FirebaseAuth.instance.authStateChanges().listen((firebaseUser) {
      // Keep local session stable across short app-close/open cycles.
      // We only clear local state on explicit logout().
      if (!_sessionLoading && firebaseUser != null && !isLoggedIn) {
        unawaited(_hydrateFromUid(firebaseUser.uid));
      }
    });
  }

  @override
  void dispose() {
    _authStateSub?.cancel();
    super.dispose();
  }

  Future<void> bootstrapSession() async {
    _sessionLoading = true;
    notifyListeners();
    User? cu = FirebaseAuth.instance.currentUser;
    cu ??= await FirebaseAuth.instance.authStateChanges().first.timeout(
      const Duration(seconds: 2),
      onTimeout: () => null,
    );
    if (cu != null) {
      // Firebase Auth has a valid user. Try to hydrate from Firestore.
      // If Firestore is unavailable (no network, timeout, etc.) fall back
      // to the locally cached profile so the user is never forced to log in
      // just because of a transient network issue.
      try {
        await _hydrateFromUid(cu.uid);
      } catch (e) {
        debugPrint('Session bootstrap – Firestore unavailable, loading cache: $e');
        final restored = await _restoreCachedSession();
        if (!restored) {
          // No cache either — leave _user/_orgId null so the app shows a
          // friendly "reconnecting" state rather than a blank crash. The
          // authStateChanges listener will keep trying.
          debugPrint('Session bootstrap – no cache found; showing login.');
          _user = null;
          _orgId = null;
        }
      }
    } else {
      // Auth restoration can briefly report null right after cold start.
      // Restore the last known local session to avoid surprise logouts.
      final restored = await _restoreCachedSession();
      if (!restored) {
        _user = null;
        _orgId = null;
      }
    }
    _sessionLoading = false;
    notifyListeners();
  }

  Future<void> _hydrateFromUid(String uid) async {
    final oid = await _fs.orgIdForUid(uid);
    final profile = await _fs.loadUserProfile(uid);
    final authEmail = FirebaseAuth.instance.currentUser?.email?.trim();
    if (profile != null &&
        authEmail != null &&
        authEmail.isNotEmpty &&
        profile.email.trim().toLowerCase() != authEmail.toLowerCase() &&
        oid != null) {
      final synced = UserModel(
        id: profile.id,
        fullName: profile.fullName,
        username: profile.username,
        email: authEmail,
        password: '',
        profileImage: profile.profileImage,
        dateOfBirth: profile.dateOfBirth,
        gender: profile.gender,
        notificationsEnabled: profile.notificationsEnabled,
      );
      await _fs.saveUserProfile(synced, oid);
      _user = synced;
    } else {
      _user = profile;
    }
    _orgId = oid;
    // Persist to local cache so future bootstraps succeed even when offline.
    if (_user != null && _orgId != null) {
      _cacheSession(_user!, _orgId!); // fire-and-forget — non-blocking
    }
    notifyListeners();
  }

  Future<bool> login(String usernameOrEmail, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final email = await _fs.resolveEmailForLogin(usernameOrEmail);
      if (email == null || email.isEmpty) {
        _error = 'Unknown username or invalid email';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await _hydrateFromUid(uid);
      if (_orgId == null || _user == null) {
        final signedEmail = FirebaseAuth.instance.currentUser?.email ?? '';
        _error = signedEmail.isEmpty
            ? 'Account profile incomplete. Contact support.'
            : 'This email ($signedEmail) has no app profile yet. Use your original app account email/username or contact support.';
        await FirebaseAuth.instance.signOut();
        _user = null;
        _orgId = null;
        _isLoading = false;
        notifyListeners();
        return false;
      }
      try {
        await PushNotificationService.instance.setNotificationsEnabled(
          enabled: _user!.notificationsEnabled,
          orgId: _orgId!,
          uid: _user!.id,
        );
      } catch (_) {}
      try {
        await PushNotificationService.instance.syncTokenForUser(
          orgId: _orgId!,
          uid: _user!.id,
        );
      } catch (_) {
        // Do not block login if token write is denied by rules.
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _error = e.message ?? 'Login failed';
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(
    String fullName,
    String username,
    String email,
    String password,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final available = await _fs.isUsernameAvailable(username);
      if (!available) {
        _error = 'Username already taken';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final user = await _fs.registerAccount(
        fullName: fullName,
        username: username,
        email: email,
        password: password,
      );
      _user = user;
      _orgId = await _fs.orgIdForUid(user.id);
      if (_orgId != null) {
        try {
          await PushNotificationService.instance.setNotificationsEnabled(
            enabled: user.notificationsEnabled,
            orgId: _orgId!,
            uid: user.id,
          );
        } catch (_) {}
        try {
          await PushNotificationService.instance.syncTokenForUser(
            orgId: _orgId!,
            uid: user.id,
          );
        } catch (_) {
          // Registration should still succeed even if token write fails.
        }
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _error = e.message ?? 'Registration failed';
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<String?> updateProfile(UserModel updated, {String? newPassword}) async {
    if (_orgId == null) return 'No organization found.';
    final oldEmail =
        (FirebaseAuth.instance.currentUser?.email ?? _user?.email ?? '').trim();
    final nextEmail = updated.email.trim();
    final oldUsername = _user?.username ?? '';
    final nextUsername = updated.username;
    final emailChanged =
        nextEmail.isNotEmpty && oldEmail.toLowerCase() != nextEmail.toLowerCase();

    try {
      if (emailChanged) {
        await FirebaseAuth.instance.currentUser
            ?.verifyBeforeUpdateEmail(
          nextEmail,
          ActionCodeSettings(
            url: 'https://coca-drinks.firebaseapp.com',
            handleCodeInApp: false,
            androidPackageName: 'com.example.coca_drinks',
            androidInstallApp: true,
            androidMinimumVersion: '21',
          ),
        );
      }

      final profileEmailToPersist = emailChanged ? oldEmail : nextEmail;
      final profileToPersist = UserModel(
        id: updated.id,
        fullName: updated.fullName,
        username: updated.username,
        email: profileEmailToPersist,
        password: '',
        profileImage: updated.profileImage,
        dateOfBirth: updated.dateOfBirth,
        gender: updated.gender,
        notificationsEnabled: updated.notificationsEnabled,
      );

      if (oldUsername != nextUsername) {
        await _fs.updateUsernameHandle(
          oldUsername: oldUsername,
          newUsername: nextUsername,
          uid: profileToPersist.id,
          email: profileToPersist.email,
        );
      }

      await _fs.saveUserProfile(profileToPersist, _orgId!);
      if (newPassword != null &&
          newPassword.isNotEmpty &&
          newPassword.length >= 6) {
        await FirebaseAuth.instance.currentUser?.updatePassword(newPassword);
      }
      _user = profileToPersist;
      try {
        await PushNotificationService.instance.setNotificationsEnabled(
          enabled: profileToPersist.notificationsEnabled,
          orgId: _orgId,
          uid: profileToPersist.id,
        );
      } catch (_) {}
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'requires-recent-login':
          return 'For security, please logout and login again before changing email.';
        case 'email-already-in-use':
          return 'That email is already used by another account.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        default:
          return e.message ?? 'Failed to update profile.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> logout() async {
    // Clear local state first so the authStateChanges listener (which fires
    // when signOut() completes) sees isLoggedIn == false and does not
    // trigger a redundant second notification.
    _user = null;
    _orgId = null;
    notifyListeners();
    // Erase the local cache so a future cold-start does not restore this session.
    await _clearCachedSession();
    try {
      await PushNotificationService.instance.clearUserToken();
    } catch (_) {
      // Do not block logout when token cleanup fails.
    }
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      // Best effort: request in-app handling with custom scheme continue URL.
      // If project config doesn't allow it yet, fallback to plain reset email.
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email.trim(),
        actionCodeSettings: ActionCodeSettings(
          url: 'ecwholesale://reset-password',
          handleCodeInApp: true,
          androidPackageName: 'com.example.coca_drinks',
          androidInstallApp: true,
          androidMinimumVersion: '21',
        ),
      );
      return null;
    } on FirebaseAuthException catch (_) {
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(
          email: email.trim(),
        );
        return null;
      } on FirebaseAuthException catch (e2) {
        return e2.message ?? 'Could not send reset link.';
      } catch (e2) {
        return e2.toString();
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> confirmPasswordReset({
    required String oobCode,
    required String newPassword,
  }) async {
    try {
      await FirebaseAuth.instance.confirmPasswordReset(
        code: oobCode,
        newPassword: newPassword,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Could not reset password.';
    } catch (e) {
      return e.toString();
    }
  }
}

class InventoryProvider extends ChangeNotifier {
  List<ProductModel> _products = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String? _orgId;

  List<ProductModel> get products => _products;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;

  List<ProductModel> get filteredProducts {
    return _products.where((p) {
      final matchesSearch = p.name.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );
      final matchesCategory =
          _selectedCategory == 'All' || p.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();
  }

  final _fs = OrgFirestoreService.instance;
  final _uuid = const Uuid();

  void setTenant(String? orgId) {
    _orgId = orgId;
  }

  Future<void> loadProducts() async {
    if (_orgId == null || _orgId!.isEmpty) {
      _products = [];
      notifyListeners();
      return;
    }
    _isLoading = true;
    notifyListeners();
    _products = await _fs.fetchProducts(_orgId!);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addProduct(ProductModel product) async {
    if (_orgId == null) return;
    await _fs.upsertProduct(_orgId!, product);
    await _notifyInventoryEvents(product, isNew: true);
    await loadProducts();
  }

  Future<void> updateProduct(ProductModel product) async {
    if (_orgId == null) return;
    await _fs.upsertProduct(_orgId!, product);
    await _notifyInventoryEvents(product, isNew: false);
    await loadProducts();
  }

  Future<void> deleteProduct(String id) async {
    if (_orgId == null) return;
    ProductModel? match;
    for (final p in _products) {
      if (p.id == id) {
        match = p;
        break;
      }
    }
    if (match != null && match.imagePath.isNotEmpty) {
      if (match.imagePath.startsWith('http')) {
        await _fs.deleteProductImageIfRemote(match.imagePath);
      } else {
        await ProductImageStorage.deleteIfExists(match.imagePath);
      }
    }
    await _fs.deleteProductDoc(_orgId!, id);
    await loadProducts();
  }

  void setSearch(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void setCategory(String c) {
    _selectedCategory = c;
    notifyListeners();
  }

  String newId() => _uuid.v4();

  Future<void> _notifyInventoryEvents(
    ProductModel product, {
    required bool isNew,
  }) async {
    try {
      await PushNotificationService.instance.showLocalMessage(
        title: isNew ? 'Product Added' : 'Product Updated',
        body: '${product.name} ${isNew ? 'added to' : 'updated in'} inventory.',
      );

      if (product.stock <= 0) {
        await PushNotificationService.instance.showLocalMessage(
          title: NotificationTemplates.outOfStockTitle,
          body: '${product.name}: ${NotificationTemplates.outOfStockBody}',
        );
      } else if (product.stock <= 5) {
        await PushNotificationService.instance.showLocalMessage(
          title: NotificationTemplates.lowStockTitle,
          body: '${product.name}: ${NotificationTemplates.lowStockBody}',
        );
      }
    } catch (_) {
      // Notifications should not block inventory operations.
    }
  }
}

class OrderProvider extends ChangeNotifier {
  List<OrderItem> _cart = [];
  List<OrderModel> _orders = [];
  bool _isLoading = false;
  DateTime? _filterDate;
  String? _orgId;

  List<OrderItem> get cart => _cart;
  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  DateTime? get filterDate => _filterDate;

  double get cartTotal => _cart.fold(0, (sum, item) => sum + item.subtotal);
  int get cartItemCount => _cart.fold(0, (sum, item) => sum + item.quantity);

  List<OrderModel> get filteredOrders {
    if (_filterDate == null) return _orders;
    return _orders
        .where(
          (o) =>
              o.createdAt.year == _filterDate!.year &&
              o.createdAt.month == _filterDate!.month &&
              o.createdAt.day == _filterDate!.day,
        )
        .toList();
  }

  final _fs = OrgFirestoreService.instance;

  void setTenant(String? orgId) {
    _orgId = orgId;
  }

  Future<void> loadOrders() async {
    if (_orgId == null || _orgId!.isEmpty) {
      _orders = [];
      notifyListeners();
      return;
    }
    _isLoading = true;
    notifyListeners();
    _orders = await _fs.fetchOrders(_orgId!);
    _isLoading = false;
    notifyListeners();
  }

  void addToCart(ProductModel product, int qty) {
    final idx = _cart.indexWhere((i) => i.product.id == product.id);
    if (idx >= 0) {
      _cart[idx].quantity += qty;
    } else {
      _cart.add(OrderItem(product: product, quantity: qty));
    }
    notifyListeners();
  }

  void removeFromCart(String productId) {
    _cart.removeWhere((i) => i.product.id == productId);
    notifyListeners();
  }

  void updateCartQty(String productId, int qty) {
    final idx = _cart.indexWhere((i) => i.product.id == productId);
    if (idx >= 0) {
      if (qty <= 0) {
        _cart.removeAt(idx);
      } else {
        _cart[idx].quantity = qty;
      }
      notifyListeners();
    }
  }

  void clearCart() {
    _cart = [];
    notifyListeners();
  }

  Future<OrderModel> placeOrder(double cashReceived) async {
    if (_orgId == null) throw StateError('No organization');
    final order = OrderModel(
      id: _fs.generateOrderId(),
      items: List.from(_cart),
      totalAmount: cartTotal,
      cashReceived: cashReceived,
      change: cashReceived - cartTotal,
      createdAt: DateTime.now(),
    );
    final products = await _fs.fetchProducts(_orgId!);
    final updated = <ProductModel>[];
    for (final item in order.items) {
      final idx = products.indexWhere((p) => p.id == item.product.id);
      if (idx < 0) {
        throw StateError(
          'Could not complete order: ${item.product.name} no longer exists in inventory.',
        );
      }
      final p = products[idx];
      if (item.quantity > p.stock) {
        throw StateError(
          'Could not complete order: ${item.product.name} only has ${p.stock} left.',
        );
      }
      final newStock = p.stock - item.quantity;
      products[idx] = p.copyWith(stock: newStock);
      updated.add(products[idx]);
    }
    await _fs.saveOrderAndStock(
      orgId: _orgId!,
      order: order,
      updatedProducts: updated,
    );
    try {
      await PushNotificationService.instance.showLocalMessage(
        title: NotificationTemplates.newOrderTitle,
        body: NotificationTemplates.newOrderBody,
      );
    } catch (_) {}
    clearCart();
    await loadOrders();
    return order;
  }

  Future<void> returnOrder(OrderModel originalOrder) async {
    if (_orgId == null) throw StateError('No organization');
    if (originalOrder.status == 'Returned') return;
    final products = await _fs.fetchProducts(_orgId!);
    final touchedIds = <String>{};
    for (final item in originalOrder.items) {
      final idx = products.indexWhere((p) => p.id == item.product.id);
      if (idx < 0) continue;
      final p = products[idx];
      products[idx] = p.copyWith(stock: p.stock + item.quantity);
      touchedIds.add(p.id);
    }
    final updatedProducts = products
        .where((p) => touchedIds.contains(p.id))
        .toList();
    await _fs.deleteOrderAndStockUpdate(
      orgId: _orgId!,
      orderId: originalOrder.id,
      updatedProducts: updatedProducts,
    );
    await loadOrders();
  }

  void setFilterDate(DateTime? d) {
    _filterDate = d;
    notifyListeners();
  }

  /// Last 7 calendar days (including today), keyed `M/d`.
  Map<String, double> getDailySales() {
    final now = DateTime.now();
    final Map<String, double> result = {};
    for (int i = 6; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day).subtract(
        Duration(days: i),
      );
      final key = '${d.month}/${d.day}';
      result[key] = _orders
          .where(
            (o) =>
                o.createdAt.year == d.year &&
                o.createdAt.month == d.month &&
                o.createdAt.day == d.day,
          )
          .fold(0.0, (s, o) => s + o.totalAmount);
    }
    return result;
  }

  /// Seven bars: ISO weeks ending with current week (Mon–Sun), label = week start `M/d`.
  Map<String, double> getWeeklyChartSevenWeeks() {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final thisWeekStart = _startOfWeek(todayDate);
    final result = <String, double>{};
    for (int w = 6; w >= 0; w--) {
      final start = thisWeekStart.subtract(Duration(days: 7 * w));
      final end = start.add(const Duration(days: 7));
      final key = '${start.month}/${start.day}';
      result[key] = _orders
          .where(
            (o) => !o.createdAt.isBefore(start) && o.createdAt.isBefore(end),
          )
          .fold(0.0, (s, o) => s + o.totalAmount);
    }
    return result;
  }

  /// Seven bars: calendar months ending with current month, label `Mon YY`.
  Map<String, double> getMonthlyChartSevenMonths() {
    final now = DateTime.now();
    final result = <String, double>{};
    for (int i = 6; i >= 0; i--) {
      final monthStart = DateTime(now.year, now.month - i, 1);
      final monthEnd = DateTime(monthStart.year, monthStart.month + 1, 1);
      final key = '${monthStart.month}/${monthStart.year % 100}';
      result[key] = _orders
          .where(
            (o) =>
                !o.createdAt.isBefore(monthStart) && o.createdAt.isBefore(monthEnd),
          )
          .fold(0.0, (s, o) => s + o.totalAmount);
    }
    return result;
  }

  DateTime _startOfWeek(DateTime d) {
    final date = DateTime(d.year, d.month, d.day);
    return date.subtract(Duration(days: date.weekday - DateTime.monday));
  }

  double get todaySales {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return _orders
        .where((o) => !o.createdAt.isBefore(start) && o.createdAt.isBefore(end))
        .fold(0.0, (s, o) => s + o.totalAmount);
  }

  /// Last 7 days inclusive of today (midnight boundaries).
  double get weeklySales {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 6));
    final end = DateTime(now.year, now.month, now.day)
        .add(const Duration(days: 1));
    return _orders
        .where(
          (o) => !o.createdAt.isBefore(start) && o.createdAt.isBefore(end),
        )
        .fold(0.0, (s, o) => s + o.totalAmount);
  }

  /// Current calendar month (local timezone).
  double get monthlySales {
    final now = DateTime.now();
    return _orders
        .where(
          (o) => o.createdAt.year == now.year && o.createdAt.month == now.month,
        )
        .fold(0.0, (s, o) => s + o.totalAmount);
  }

  /// Lifetime units sold per product id (from stored order line items).
  Map<String, int> get soldQuantityByProductId {
    final Map<String, int> counts = {};
    for (final order in _orders) {
      for (final item in order.items) {
        final id = item.product.id;
        counts[id] = (counts[id] ?? 0) + item.quantity;
      }
    }
    return counts;
  }

  /// Product ids ranked by units sold (highest first); only ids with sales > 0.
  List<String> get productIdsBySalesDescending {
    final entries = soldQuantityByProductId.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => e.key).toList();
  }

  /// Shows a "Top Seller" ribbon on the best-selling products (up to
  /// [maxBadges], and fewer than [minBadges] only when fewer products have sales).
  Set<String> topSellerProductIds({int minBadges = 5, int maxBadges = 12}) {
    final ranked = productIdsBySalesDescending;
    if (ranked.isEmpty) return {};
    final count = ranked.length < minBadges
        ? ranked.length
        : min(ranked.length, maxBadges);
    return ranked.take(count).toSet();
  }

  /// All-time top sellers (used on Home preview).
  List<MapEntry<String, int>> getMostSoldProducts() {
    final Map<String, int> counts = {};
    for (var order in _orders) {
      for (var item in order.items) {
        counts[item.product.name] =
            (counts[item.product.name] ?? 0) + item.quantity;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(5).toList();
  }

  /// Orders whose [createdAt] falls on the same local calendar day as [day].
  List<OrderModel> ordersOnCalendarDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final next = d.add(const Duration(days: 1));
    return _orders
        .where(
          (o) =>
              !o.createdAt.isBefore(d) && o.createdAt.isBefore(next),
        )
        .toList();
  }

  /// All products sold on [day], ranked by quantity (no cap).
  List<MapEntry<String, int>> getMostSoldProductsForDay(DateTime day) {
    final Map<String, int> counts = {};
    for (final order in ordersOnCalendarDay(day)) {
      for (final item in order.items) {
        counts[item.product.name] =
            (counts[item.product.name] ?? 0) + item.quantity;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted;
  }
}

class BarberDeduction {
  final String id;
  final String note;
  final double amount;
  final DateTime createdAt;

  BarberDeduction({
    required this.id,
    required this.note,
    required this.amount,
    required this.createdAt,
  });

  factory BarberDeduction.fromMap(Map<String, dynamic> m) => BarberDeduction(
        id: (m['id'] as String?) ?? '',
        note: (m['note'] as String?) ?? '',
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse((m['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'note': note,
        'amount': amount,
        'createdAt': createdAt.toIso8601String(),
      };
}

class BarberCutSession {
  final String id;
  final int count;
  final DateTime createdAt;
  final String? type;

  BarberCutSession({
    required this.id,
    required this.count,
    required this.createdAt,
    this.type = 'regular',
  });

  String get resolvedType =>
      (type ?? '').toLowerCase() == 'ot' ? 'ot' : 'regular';

  factory BarberCutSession.fromMap(Map<String, dynamic> m) => BarberCutSession(
        id: (m['id'] as String?) ?? '',
        count: (m['count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse((m['createdAt'] as String?) ?? '') ??
            DateTime.now(),
        type: ((m['type'] as String?) ?? 'regular').toLowerCase() == 'ot'
            ? 'ot'
            : 'regular',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'count': count,
        'createdAt': createdAt.toIso8601String(),
        'type': resolvedType,
      };
}

class BarberTimeLog {
  final String id;
  final DateTime timeIn;
  final DateTime? timeOut;

  BarberTimeLog({
    required this.id,
    required this.timeIn,
    this.timeOut,
  });

  factory BarberTimeLog.fromMap(Map<String, dynamic> m) => BarberTimeLog(
        id: (m['id'] as String?) ?? '',
        timeIn: DateTime.tryParse((m['timeIn'] as String?) ?? '') ??
            DateTime.now(),
        timeOut: DateTime.tryParse((m['timeOut'] as String?) ?? ''),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'timeIn': timeIn.toIso8601String(),
        'timeOut': timeOut?.toIso8601String(),
      };
}

class BarberRecord {
  final String id;
  final String name;
  final int cutCount;
  final double sharePerCut;
  final double overtimeRate;
  final String? currentCutType;
  final List<BarberDeduction> deductions;
  final List<BarberCutSession> cutSessions;
  final List<BarberTimeLog>? _timeLogs;
  List<BarberTimeLog> get timeLogs => _timeLogs ?? const <BarberTimeLog>[];

  BarberRecord({
    required this.id,
    required this.name,
    required this.cutCount,
    required this.sharePerCut,
    required this.overtimeRate,
    required this.currentCutType,
    required this.deductions,
    required this.cutSessions,
    required List<BarberTimeLog>? timeLogs,
  }) : _timeLogs = timeLogs;

  String get resolvedCurrentCutType =>
      (currentCutType ?? '').toLowerCase() == 'ot' ? 'ot' : 'regular';

  factory BarberRecord.fromMap(Map<String, dynamic> m) {
    final rawD = m['deductions'];
    final deductions = rawD is List
        ? rawD
            .whereType<Map>()
            .map((e) => BarberDeduction.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : <BarberDeduction>[];
    final rawC = m['cutSessions'];
    final cutSessions = rawC is List
        ? rawC
            .whereType<Map>()
            .map((e) => BarberCutSession.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : <BarberCutSession>[];
    final rawT = m['timeLogs'];
    final timeLogs = rawT is List
        ? rawT
            .whereType<Map>()
            .map((e) => BarberTimeLog.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : <BarberTimeLog>[];
    return BarberRecord(
      id: (m['id'] as String?) ?? '',
      name: (m['name'] as String?) ?? '',
      cutCount: (m['cutCount'] as num?)?.toInt() ?? 0,
      sharePerCut: (m['sharePerCut'] as num?)?.toDouble() ?? 0,
      overtimeRate: (m['overtimeRate'] as num?)?.toDouble() ?? 0,
      currentCutType:
          ((m['currentCutType'] as String?) ?? 'regular').toLowerCase() == 'ot'
              ? 'ot'
              : 'regular',
      deductions: deductions,
      cutSessions: cutSessions,
      timeLogs: timeLogs,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'cutCount': totalCuts(),
        'sharePerCut': sharePerCut,
        'overtimeRate': overtimeRate,
        'currentCutType': resolvedCurrentCutType,
        'deductions': deductions.map((d) => d.toMap()).toList(),
        'cutSessions': cutSessions.map((c) => c.toMap()).toList(),
        'timeLogs': timeLogs.map((t) => t.toMap()).toList(),
      };

  int totalCuts() {
    if (cutSessions.isNotEmpty) {
      return cutSessions.fold<int>(0, (sum, c) => sum + c.count);
    }
    return cutCount;
  }

  double _rateForSession(BarberCutSession session) =>
      session.resolvedType == 'ot' ? overtimeRate : sharePerCut;

  double grossIncome() {
    if (cutSessions.isNotEmpty) {
      return cutSessions.fold<double>(
        0,
        (sum, s) => sum + (s.count * _rateForSession(s)),
      );
    }
    return totalCuts() * sharePerCut;
  }
  double totalDeductions() =>
      deductions.fold<double>(0, (sum, item) => sum + item.amount);
  double netIncome() => grossIncome() - totalDeductions();

  bool isTimedIn() {
    for (var i = timeLogs.length - 1; i >= 0; i--) {
      if (timeLogs[i].timeOut == null) return true;
    }
    return false;
  }
}

/// Single timeline row for barbershop cut / cash advance history.
class BarberHistoryEntry {
  final DateTime at;
  final String barberId;
  final String barberName;
  /// 'cut' or 'advance'
  final String type;
  final int? cutCount;
  final String? cutType;
  final String? note;
  final double? amount;

  const BarberHistoryEntry({
    required this.at,
    required this.barberId,
    required this.barberName,
    required this.type,
    this.cutCount,
    this.cutType,
    this.note,
    this.amount,
  });
}

class BarbershopProvider extends ChangeNotifier {
  String? _orgId;
  bool _isLoading = false;
  double _haircutPrice = 0;
  List<BarberRecord> _barbers = [];
  String? _error;
  final _uuid = const Uuid();
  final _fs = OrgFirestoreService.instance;

  bool get isLoading => _isLoading;
  double get haircutPrice => _haircutPrice;
  List<BarberRecord> get barbers => _barbers;
  String? get error => _error;

  int get totalCutsAll => _barbers.fold<int>(0, (s, b) => s + b.totalCuts());

  int get totalBarberCount => _barbers.length;

  /// Shop revenue from haircuts: price × cuts (all barbers).
  double get totalShopHaircutIncome =>
      _barbers.fold<double>(0, (s, b) => s + haircutPrice * b.totalCuts());

  /// Shop margin if you treat (haircut price − barber share) as profit per cut.
  double get totalShopHaircutProfit => _barbers.fold<double>(
        0,
        (s, b) => s + (haircutPrice - b.sharePerCut) * b.totalCuts(),
      );

  List<BarberHistoryEntry> get historyEntriesNewestFirst {
    final out = <BarberHistoryEntry>[];
    for (final b in _barbers) {
      for (final c in b.cutSessions) {
        out.add(
          BarberHistoryEntry(
            at: c.createdAt,
            barberId: b.id,
            barberName: b.name,
            type: 'cut',
            cutCount: c.count,
            cutType: c.resolvedType,
          ),
        );
      }
      for (final d in b.deductions) {
        out.add(
          BarberHistoryEntry(
            at: d.createdAt,
            barberId: b.id,
            barberName: b.name,
            type: 'advance',
            note: d.note,
            amount: d.amount,
          ),
        );
      }
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  void setTenant(String? orgId) {
    _orgId = orgId;
  }

  Future<void> load({bool silent = false}) async {
    if (_orgId == null || _orgId!.isEmpty) {
      _haircutPrice = 0;
      _barbers = [];
      _error = null;
      notifyListeners();
      return;
    }
    if (!silent) {
      _isLoading = true;
    }
    _error = null;
    notifyListeners();
    try {
      _haircutPrice = await _fs.loadHaircutPrice(_orgId!);
      final raw = await _fs.fetchBarbers(_orgId!);
      _barbers = raw.map(BarberRecord.fromMap).toList();
    } catch (e) {
      _haircutPrice = 0;
      _barbers = [];
      _error = e.toString();
    }
    if (!silent) {
      _isLoading = false;
    }
    notifyListeners();
  }

  Future<void> setHaircutPrice(double value) async {
    if (_orgId == null) return;
    try {
      _haircutPrice = value;
      _error = null;
      notifyListeners();
      await _fs.saveHaircutPrice(_orgId!, value);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> addBarber(
    String name, {
    double? sharePerCut,
    double? overtimeRate,
  }) async {
    if (_orgId == null) return;
    final barber = BarberRecord(
      id: _uuid.v4(),
      name: name.trim(),
      cutCount: 0,
      sharePerCut: sharePerCut ?? _haircutPrice,
      overtimeRate: overtimeRate ?? 0,
      currentCutType: 'regular',
      deductions: const [],
      cutSessions: const [],
      timeLogs: const [],
    );
    try {
      _error = null;
      await _fs.upsertBarber(_orgId!, barber.toMap());
      await load(silent: true);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> updateBarber(BarberRecord barber) async {
    if (_orgId == null) return;
    try {
      _error = null;
      await _fs.upsertBarber(_orgId!, barber.toMap());
      await load(silent: true);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> deleteBarber(String barberId) async {
    if (_orgId == null) return;
    try {
      _error = null;
      await _fs.deleteBarber(_orgId!, barberId);
      await load(silent: true);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> setCutCount(String barberId, int count) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0) return;
    final b = _barbers[i];
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: count < 0 ? 0 : count,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: b.deductions,
      cutSessions: b.cutSessions,
      timeLogs: b.timeLogs,
    ));
  }

  Future<void> setShare(String barberId, double share) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0) return;
    final b = _barbers[i];
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount,
      sharePerCut: share < 0 ? 0 : share,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: b.deductions,
      cutSessions: b.cutSessions,
      timeLogs: b.timeLogs,
    ));
  }

  Future<void> addDeduction(
    String barberId, {
    required String note,
    required double amount,
  }) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0 || amount <= 0) return;
    final b = _barbers[i];
    final updated = [
      ...b.deductions,
      BarberDeduction(
        id: _uuid.v4(),
        note: note.trim(),
        amount: amount,
        createdAt: DateTime.now(),
      ),
    ];
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: updated,
      cutSessions: b.cutSessions,
      timeLogs: b.timeLogs,
    ));
    try {
      await PushNotificationService.instance.showLocalMessage(
        title: NotificationTemplates.cashAdvanceAddedTitle,
        body: NotificationTemplates.cashAdvanceAddedBody(b.name),
      );
    } catch (_) {}
  }

  Future<void> addCutSession(
    String barberId,
    int count, {
    String? type,
  }) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0 || count <= 0) return;
    final b = _barbers[i];
    final normalizedType = (type ?? b.resolvedCurrentCutType).toLowerCase() == 'ot'
        ? 'ot'
        : 'regular';
    final sessions = [
      ...b.cutSessions,
      BarberCutSession(
        id: _uuid.v4(),
        count: count,
        createdAt: DateTime.now(),
        type: normalizedType,
      ),
    ];
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount + count,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: normalizedType,
      deductions: b.deductions,
      cutSessions: sessions,
      timeLogs: b.timeLogs,
    ));
    try {
      await PushNotificationService.instance.showLocalMessage(
        title: NotificationTemplates.barbershopSummaryTitle,
        body: NotificationTemplates.barbershopSummaryBody,
      );
    } catch (_) {}
  }

  Future<void> updateDeduction(
    String barberId,
    BarberDeduction deduction, {
    required String note,
    required double amount,
  }) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0 || amount < 0) return;
    final b = _barbers[i];
    final updated = b.deductions.map((d) {
      if (d.id != deduction.id) return d;
      return BarberDeduction(
        id: d.id,
        note: note.trim(),
        amount: amount,
        createdAt: d.createdAt,
      );
    }).toList();
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: updated,
      cutSessions: b.cutSessions,
      timeLogs: b.timeLogs,
    ));
  }

  Future<void> deleteDeduction(String barberId, String deductionId) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0) return;
    final b = _barbers[i];
    final updated = b.deductions.where((d) => d.id != deductionId).toList();
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: updated,
      cutSessions: b.cutSessions,
      timeLogs: b.timeLogs,
    ));
  }

  /// Positive: add a cut session. Negative: remove from the tail of sessions.
  Future<void> adjustCutsBy(String barberId, int delta) async {
    if (delta == 0) return;
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0) return;
    final b = _barbers[i];
    if (delta > 0) {
      await addCutSession(barberId, delta);
      return;
    }
    int remain = -delta;
    var sessions = List<BarberCutSession>.from(b.cutSessions);
    if (sessions.isEmpty) {
      final current = b.totalCuts();
      if (current == 0) return;
      final next = (current - remain) < 0 ? 0 : (current - remain);
      await updateBarber(BarberRecord(
        id: b.id,
        name: b.name,
        cutCount: next,
        sharePerCut: b.sharePerCut,
        overtimeRate: b.overtimeRate,
        currentCutType: b.resolvedCurrentCutType,
        deductions: b.deductions,
        cutSessions: const [],
        timeLogs: b.timeLogs,
      ));
      return;
    }
    for (var j = sessions.length - 1; j >= 0 && remain > 0; j--) {
      final s = sessions[j];
      if (s.count <= remain) {
        remain -= s.count;
        sessions.removeAt(j);
      } else {
        sessions[j] = BarberCutSession(
          id: s.id,
          count: s.count - remain,
          createdAt: s.createdAt,
          type: s.resolvedType,
        );
        remain = 0;
      }
    }
    final newTotal = sessions.fold<int>(0, (sum, x) => sum + x.count);
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: newTotal,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: b.deductions,
      cutSessions: sessions,
      timeLogs: b.timeLogs,
    ));
  }

  Future<void> toggleTimeInOut(String barberId) async {
    final i = _barbers.indexWhere((b) => b.id == barberId);
    if (i < 0) return;
    final b = _barbers[i];
    final logs = List<BarberTimeLog>.from(b.timeLogs);
    var openIndex = -1;
    for (var idx = logs.length - 1; idx >= 0; idx--) {
      if (logs[idx].timeOut == null) {
        openIndex = idx;
        break;
      }
    }
    late final String notificationTitle;
    late final String notificationBody;
    if (openIndex >= 0) {
      final current = logs[openIndex];
      logs[openIndex] = BarberTimeLog(
        id: current.id,
        timeIn: current.timeIn,
        timeOut: DateTime.now(),
      );
      notificationTitle = NotificationTemplates.barberTimedOutTitle;
      notificationBody = NotificationTemplates.barberTimedOutBody(b.name);
    } else {
      logs.add(
        BarberTimeLog(
          id: _uuid.v4(),
          timeIn: DateTime.now(),
        ),
      );
      notificationTitle = NotificationTemplates.barberTimedInTitle;
      notificationBody = NotificationTemplates.barberTimedInBody(b.name);
    }
    await updateBarber(BarberRecord(
      id: b.id,
      name: b.name,
      cutCount: b.cutCount,
      sharePerCut: b.sharePerCut,
      overtimeRate: b.overtimeRate,
      currentCutType: b.resolvedCurrentCutType,
      deductions: b.deductions,
      cutSessions: b.cutSessions,
      timeLogs: logs,
    ));
    try {
      await PushNotificationService.instance.showLocalMessage(
        title: notificationTitle,
        body: notificationBody,
      );
    } catch (_) {}
  }
}
