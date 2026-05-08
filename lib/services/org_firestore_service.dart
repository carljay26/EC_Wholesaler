// lib/services/org_firestore_service.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';

String _normalizeHandle(String username) => username.trim().toLowerCase();

DateTime _parseFirestoreDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
  return DateTime.now();
}

double _parseNumToDouble(dynamic v, {double fallback = 0}) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

/// Multi-tenant paths: `organizations/{orgId}/products|orders` and `users/{uid}`.
class OrgFirestoreService {
  OrgFirestoreService._();
  static final OrgFirestoreService instance = OrgFirestoreService._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  CollectionReference<Map<String, dynamic>> _productsCol(String orgId) =>
      _db.collection('organizations').doc(orgId).collection('products');

  CollectionReference<Map<String, dynamic>> _ordersCol(String orgId) =>
      _db.collection('organizations').doc(orgId).collection('orders');

  DocumentReference<Map<String, dynamic>> _barbershopConfigDoc(String orgId) => _db
      .collection('organizations')
      .doc(orgId)
      .collection('barbershop')
      .doc('config');

  CollectionReference<Map<String, dynamic>> _barbersCol(String orgId) => _db
      .collection('organizations')
      .doc(orgId)
      .collection('barbershop')
      .doc('config')
      .collection('barbers');

  DocumentReference<Map<String, dynamic>> _printLockDoc(String orgId) => _db
      .collection('organizations')
      .doc(orgId)
      .collection('_runtime')
      .doc('printer_lock');

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _fcmTokenDoc({
    required String orgId,
    required String uid,
    required String token,
  }) =>
      _db
          .collection('organizations')
          .doc(orgId)
          .collection('users')
          .doc(uid)
          .collection('fcm_tokens')
          .doc(token);

  DocumentReference<Map<String, dynamic>> _handleDoc(String handle) =>
      _db.collection('user_handles').doc(handle);

  String generateOrderId() {
    final now = DateTime.now();
    return 'ORD-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(8)}';
  }

  Future<String?> resolveEmailForLogin(String input) async {
    final trimmed = input.trim();
    if (trimmed.contains('@')) return trimmed;
    final snap = await _handleDoc(_normalizeHandle(trimmed)).get();
    if (!snap.exists) return null;
    return snap.data()?['email'] as String?;
  }

  Future<bool> isUsernameAvailable(String username) async {
    final snap = await _handleDoc(_normalizeHandle(username)).get();
    return !snap.exists;
  }

  /// Creates Auth user, org, user profile, and username handle.
  Future<UserModel> registerAccount({
    required String fullName,
    required String username,
    required String email,
    required String password,
    String gender = 'Male',
    String? dateOfBirth,
  }) async {
    final handle = _normalizeHandle(username);
    if (handle.length < 3) {
      throw FirebaseAuthException(
        code: 'weak-username',
        message: 'Username too short',
      );
    }
    final handleSnap = await _handleDoc(handle).get();
    if (handleSnap.exists) {
      throw FirebaseAuthException(
        code: 'username-in-use',
        message: 'Username already taken',
      );
    }

    UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException {
      rethrow;
    }
    final uid = cred.user!.uid;
    final orgId = _uuid.v4();

    final user = UserModel(
      id: uid,
      fullName: fullName.trim(),
      username: username.trim(),
      email: email.trim(),
      password: '',
      gender: gender,
      dateOfBirth: dateOfBirth,
    );

    try {
      final batch = _db.batch();
      batch.set(_db.collection('organizations').doc(orgId), {
        'name': "${fullName.trim()}'s store",
        'ownerUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_userDoc(uid), {
        ...user.toFirestoreMap(),
        'orgId': orgId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_handleDoc(handle), {
        'uid': uid,
        'email': email.trim(),
      });
      await batch.commit();
    } catch (_) {
      try {
        await cred.user?.delete();
      } catch (_) {}
      rethrow;
    }
    return user;
  }

  Future<UserModel?> loadUserProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists) return null;
    return userFromFirestore(snap.data()!, uid);
  }

  Future<String?> orgIdForUid(String uid) async {
    final snap = await _userDoc(uid).get();
    return snap.data()?['orgId'] as String?;
  }

  Future<void> saveUserProfile(UserModel user, String orgId) async {
    await _userDoc(user.id).set({
      ...user.toFirestoreMap(),
      'orgId': orgId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> saveFcmToken({
    required String orgId,
    required String uid,
    required String token,
  }) async {
    await _fcmTokenDoc(orgId: orgId, uid: uid, token: token).set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteFcmToken({
    required String orgId,
    required String uid,
    required String token,
  }) async {
    await _fcmTokenDoc(orgId: orgId, uid: uid, token: token).delete();
  }

  Future<void> updateUsernameHandle({
    required String oldUsername,
    required String newUsername,
    required String uid,
    required String email,
  }) async {
    final oldH = _normalizeHandle(oldUsername);
    final newH = _normalizeHandle(newUsername);
    if (oldH == newH) return;
    final newSnap = await _handleDoc(newH).get();
    if (newSnap.exists && newSnap.data()?['uid'] != uid) {
      throw StateError('Username already taken');
    }
    final batch = _db.batch();
    if (oldH.isNotEmpty) {
      batch.delete(_handleDoc(oldH));
    }
    batch.set(_handleDoc(newH), {'uid': uid, 'email': email});
    await batch.commit();
  }

  Future<void> updateHandleEmail({
    required String username,
    required String uid,
    required String email,
  }) async {
    final handle = _normalizeHandle(username);
    if (handle.isEmpty) return;
    await _handleDoc(handle).set({
      'uid': uid,
      'email': email.trim(),
    }, SetOptions(merge: true));
  }

  Future<List<ProductModel>> fetchProducts(String orgId) async {
    final snap = await _productsCol(orgId).get();
    final list = snap.docs
        .map((d) => productFromFirestore(d.id, d.data()))
        .toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> upsertProduct(String orgId, ProductModel product) async {
    await _productsCol(orgId).doc(product.id).set({
      ...product.toFirestoreMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteProductDoc(String orgId, String productId) async {
    await _productsCol(orgId).doc(productId).delete();
  }

  Future<String?> uploadProductImage({
    required String orgId,
    required String productId,
    required String localPath,
  }) async {
    if (localPath.isEmpty) return null;
    if (localPath.startsWith('http')) return localPath;
    final ref = _storage.ref(
      'organizations/$orgId/products/$productId/image.jpg',
    );
    if (kIsWeb) {
      final bytes = await XFile(localPath).readAsBytes();
      await ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      return ref.getDownloadURL();
    }
    final file = File(localPath);
    if (!await file.exists()) return null;
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<void> deleteProductImageIfRemote(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) return;
    if (!imageUrl.contains('firebasestorage')) return;
    try {
      await _storage.refFromURL(imageUrl).delete();
    } catch (_) {}
  }

  Future<List<OrderModel>> fetchOrders(String orgId) async {
    final snap = await _ordersCol(orgId).get();
    final list = snap.docs.map((d) {
      final m = Map<String, dynamic>.from(d.data());
      m['id'] = d.id;
      return orderFromFirestore(m);
    }).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> saveOrderAndStock({
    required String orgId,
    required OrderModel order,
    required List<ProductModel> updatedProducts,
  }) async {
    final batch = _db.batch();
    final oref = _ordersCol(orgId).doc(order.id);
    batch.set(oref, order.toFirestoreMap());
    for (final p in updatedProducts) {
      batch.set(
        _productsCol(orgId).doc(p.id),
        {
          ...p.toFirestoreMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> deleteOrderAndStockUpdate({
    required String orgId,
    required String orderId,
    required List<ProductModel> updatedProducts,
  }) async {
    final batch = _db.batch();
    final oref = _ordersCol(orgId).doc(orderId);
    batch.delete(oref);
    for (final p in updatedProducts) {
      batch.set(
        _productsCol(orgId).doc(p.id),
        {
          ...p.toFirestoreMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<double> loadHaircutPrice(String orgId) async {
    final snap = await _barbershopConfigDoc(orgId).get();
    final data = snap.data();
    return _parseNumToDouble(data?['haircutPrice']);
  }

  Future<void> saveHaircutPrice(String orgId, double price) async {
    await _barbershopConfigDoc(orgId).set({
      'haircutPrice': price,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> fetchBarbers(String orgId) async {
    final snap = await _barbersCol(orgId).get();
    final out = snap.docs.map((d) {
      final m = Map<String, dynamic>.from(d.data());
      m['id'] = d.id;
      return m;
    }).toList();
    out.sort((a, b) => (a['name'] as String? ?? '')
        .toLowerCase()
        .compareTo((b['name'] as String? ?? '').toLowerCase()));
    return out;
  }

  Future<void> upsertBarber(String orgId, Map<String, dynamic> barber) async {
    final id = barber['id'] as String? ?? '';
    if (id.isEmpty) throw StateError('Missing barber id');
    await _barbersCol(orgId).doc(id).set({
      ...barber,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteBarber(String orgId, String barberId) async {
    await _barbersCol(orgId).doc(barberId).delete();
  }

  Future<bool> tryAcquirePrinterLock({
    required String orgId,
    required String holderId,
    required Duration ttl,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final leaseUntil = now + ttl.inMilliseconds;
    final ref = _printLockDoc(orgId);
    return _db.runTransaction<bool>((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      final lockedBy = data?['holderId'] as String?;
      final until = (data?['leaseUntilMs'] as num?)?.toInt() ?? 0;
      final bool lockExpired = until <= now;
      final bool lockOwnedByMe = lockedBy == holderId;
      if (!snap.exists || lockExpired || lockOwnedByMe) {
        tx.set(ref, {
          'holderId': holderId,
          'leaseUntilMs': leaseUntil,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        return true;
      }
      return false;
    });
  }

  Future<void> releasePrinterLock({
    required String orgId,
    required String holderId,
  }) async {
    final ref = _printLockDoc(orgId);
    await _db.runTransaction<void>((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data();
      if ((data?['holderId'] as String?) != holderId) return;
      tx.delete(ref);
    });
  }
}

ProductModel productFromFirestore(String id, Map<String, dynamic> m) {
  return ProductModel(
    id: id,
    name: m['name'] as String? ?? '',
    category: m['category'] as String? ?? 'Softdrinks',
    price: _parseNumToDouble(m['price']),
    profit: _parseNumToDouble(m['profit']),
    stock: (m['stock'] as num?)?.toInt() ?? 0,
    quantity: (m['quantity'] as num?)?.toInt() ?? 1,
    imagePath: m['imagePath'] as String? ?? '',
    createdAt: m['createdAt'] != null
        ? _parseFirestoreDate(m['createdAt'])
        : DateTime.now(),
    updatedAt: m['updatedAt'] != null
        ? _parseFirestoreDate(m['updatedAt'])
        : DateTime.now(),
  );
}

OrderModel orderFromFirestore(Map<String, dynamic> m) {
  final items = (m['items'] as List<dynamic>? ?? []).map((raw) {
    final i = raw as Map<String, dynamic>;
    final pmap = i['product'] as Map<String, dynamic>? ?? {};
    final pid = (i['productId'] as String?)?.isNotEmpty == true
        ? i['productId'] as String
        : (pmap['id'] as String? ?? '');
    final product = productFromFirestore(pid, pmap);
    return OrderItem(
      product: product,
      quantity: (i['quantity'] as num?)?.toInt() ?? 0,
    );
  }).toList();
  return OrderModel(
    id: m['id'] as String? ?? '',
    items: items,
    totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0,
    cashReceived: (m['cashReceived'] as num?)?.toDouble() ?? 0,
    change: (m['change'] as num?)?.toDouble() ?? 0,
    createdAt: _parseFirestoreDate(m['createdAt']),
    status: m['status'] as String? ?? 'Completed',
  );
}

UserModel userFromFirestore(Map<String, dynamic> m, String uid) => UserModel(
      id: uid,
      fullName: m['fullName'] as String? ?? '',
      username: m['username'] as String? ?? '',
      email: m['email'] as String? ?? '',
      password: '',
      profileImage: m['profileImage'] as String?,
      dateOfBirth: m['dateOfBirth'] as String?,
      gender: m['gender'] as String? ?? 'Male',
      notificationsEnabled: m['notificationsEnabled'] as bool? ?? true,
    );

extension ProductFirestoreX on ProductModel {
  Map<String, dynamic> toFirestoreMap() => {
        'name': name,
        'category': category,
        'price': price,
        'profit': profit,
        'stock': stock,
        'quantity': quantity,
        'imagePath': imagePath,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };
}

extension OrderFirestoreX on OrderModel {
  Map<String, dynamic> toFirestoreMap() => {
        'id': id,
        'items': items.map((i) => i.toFirestoreMap()).toList(),
        'totalAmount': totalAmount,
        'cashReceived': cashReceived,
        'change': change,
        'createdAt': Timestamp.fromDate(createdAt),
        'status': status,
      };
}

extension OrderItemFirestoreX on OrderItem {
  Map<String, dynamic> toFirestoreMap() => {
        'productId': product.id,
        'product': {
          'id': product.id,
          'name': product.name,
          'category': product.category,
          'price': product.price,
          'profit': product.profit,
          'stock': product.stock,
          'quantity': product.quantity,
          'imagePath': product.imagePath,
          'createdAt': Timestamp.fromDate(product.createdAt),
          'updatedAt': Timestamp.fromDate(product.updatedAt),
        },
        'quantity': quantity,
      };
}

extension UserFirestoreX on UserModel {
  Map<String, dynamic> toFirestoreMap() => {
        'fullName': fullName,
        'username': username,
        'email': email,
        'gender': gender,
        'dateOfBirth': dateOfBirth,
        'profileImage': profileImage,
        'notificationsEnabled': notificationsEnabled,
      };
}
