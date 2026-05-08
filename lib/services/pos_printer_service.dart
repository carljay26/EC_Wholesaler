// lib/services/pos_printer_service.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unified_esc_pos_printer/unified_esc_pos_printer.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'org_firestore_service.dart';

String _printMoney(num value) => NumberFormat('#,##0.00').format(value);

/// Persists POS thermal printer settings and builds ESC/POS test tickets.
class PosPrinterService {
  PosPrinterService._();

  static const _prefsKey = 'pos_printer_config_v1';
  static const _autoPrintProductIdsKey = 'autoPrintProductIds';
  static const _uuid = Uuid();

  static Map<String, dynamic>? _rawPrefsCache;
  static ({PrinterDevice device, int paperMm})? _savedPrinterCache;
  static Future<void> _printQueueTail = Future<void>.value();
  static final String _instanceId = _uuid.v4();
  static const Duration _warmConnectionTtl = Duration(seconds: 35);
  static PrinterManager? _warmManager;
  static String? _warmDeviceKey;
  static DateTime? _warmUntil;
  static Timer? _warmDisposeTimer;

  static void _clearPrefsCaches() {
    _rawPrefsCache = null;
    _savedPrinterCache = null;
  }

  static String _deviceKey(PrinterDevice d) {
    if (d is BluetoothPrinterDevice) return 'bt:${d.address}';
    if (d is BlePrinterDevice) return 'ble:${d.deviceId}';
    return '${d.connectionType}:${d.name}';
  }

  static Future<void> _disposeWarmManager() async {
    _warmDisposeTimer?.cancel();
    _warmDisposeTimer = null;
    final mgr = _warmManager;
    _warmManager = null;
    _warmDeviceKey = null;
    _warmUntil = null;
    if (mgr != null) {
      try {
        await mgr.dispose();
      } catch (_) {}
    }
  }

  static void _scheduleWarmDispose() {
    _warmDisposeTimer?.cancel();
    _warmDisposeTimer = Timer(_warmConnectionTtl, () async {
      await _disposeWarmManager();
    });
  }

  static Future<void> _promoteWarmManager(
    PrinterManager manager,
    String deviceKey,
  ) async {
    if (!identical(_warmManager, manager)) {
      await _disposeWarmManager();
      _warmManager = manager;
      _warmDeviceKey = deviceKey;
    }
    _warmUntil = DateTime.now().add(_warmConnectionTtl);
    _scheduleWarmDispose();
  }

  /// Prime SharedPreferences + parsed printer so the first print tap is faster.
  static void prefetchSavedPrinter() {
    scheduleMicrotask(() async {
      try {
        await loadSavedPrinter();
      } catch (_) {}
    });
  }

  static Future<Map<String, dynamic>?> loadRaw() async {
    if (_rawPrefsCache != null) return _rawPrefsCache;
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_prefsKey);
    if (s == null || s.isEmpty) return null;
    try {
      _rawPrefsCache = jsonDecode(s) as Map<String, dynamic>;
      return _rawPrefsCache;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveRaw(Map<String, dynamic> map) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_prefsKey, jsonEncode(map));
    _clearPrefsCaches();
    await _disposeWarmManager();
  }

  static Future<void> clearSaved() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_prefsKey);
    _clearPrefsCaches();
    await _disposeWarmManager();
  }

  static Future<Set<String>> loadAutoPrintProductIds() async {
    final raw = await loadRaw();
    if (raw == null) return <String>{};
    final list = raw[_autoPrintProductIdsKey];
    if (list is! List) return <String>{};
    return list
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
  }

  static Future<void> saveAutoPrintProductIds(Set<String> productIds) async {
    final raw = await loadRaw() ?? <String, dynamic>{};
    raw[_autoPrintProductIdsKey] = productIds.toList()..sort();
    await saveRaw(raw);
  }

  static Future<bool> shouldAutoPrintOrder(OrderModel order) async {
    final selectedIds = await loadAutoPrintProductIds();
    if (selectedIds.isEmpty) return false;
    return order.items.any((item) => selectedIds.contains(item.product.id));
  }

  static PaperSize paperSizeFromMm(int mm) =>
      mm >= 80 ? PaperSize.mm80 : PaperSize.mm58;

  static Map<String, dynamic>? deviceToMap(PrinterDevice device) {
    if (device is BluetoothPrinterDevice) {
      return {
        'kind': 'bt',
        'name': device.name,
        'address': device.address,
      };
    }
    if (device is BlePrinterDevice) {
      return {
        'kind': 'ble',
        'name': device.name,
        'deviceId': device.deviceId,
        if (device.serviceUuid != null) 'serviceUuid': device.serviceUuid,
        if (device.txCharacteristicUuid != null)
          'txCharacteristicUuid': device.txCharacteristicUuid,
      };
    }
    return null;
  }

  static PrinterDevice? deviceFromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final kind = map['kind'] as String?;
    if (kind == 'bt') {
      final address = map['address'] as String?;
      if (address == null || address.isEmpty) return null;
      return BluetoothPrinterDevice(
        name: (map['name'] as String?)?.trim().isNotEmpty == true
            ? map['name'] as String
            : 'Bluetooth printer',
        address: address,
      );
    }
    if (kind == 'ble') {
      final id = map['deviceId'] as String?;
      if (id == null || id.isEmpty) return null;
      return BlePrinterDevice(
        name: (map['name'] as String?)?.trim().isNotEmpty == true
            ? map['name'] as String
            : 'BLE printer',
        deviceId: id,
        serviceUuid: map['serviceUuid'] as String?,
        txCharacteristicUuid: map['txCharacteristicUuid'] as String?,
      );
    }
    return null;
  }

  static Future<T> _enqueuePrintJob<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _printQueueTail = _printQueueTail.catchError((_) {}).then((_) async {
      try {
        final out = await task();
        completer.complete(out);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  static String _friendlyPrintError(Object err) {
    final msg = err.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('timeout')) {
      return 'Printer timed out. Ensure it is on, nearby, and connected.';
    }
    if (lower.contains('busy') ||
        lower.contains('already connected') ||
        lower.contains('in progress')) {
      return 'Printer is busy. Please wait a few seconds and try again.';
    }
    if (lower.contains('bluetooth')) {
      return 'Bluetooth error while printing. Check connection and permissions.';
    }
    return msg;
  }

  static Future<String?> _runPrintWithReconnect({
    required PrinterDevice device,
    required Future<void> Function(PrinterManager manager) onConnected,
  }) async {
    const maxAttempts = 4;
    Object? lastError;
    final deviceKey = _deviceKey(device);
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      PrinterManager? manager;
      var usingWarmManager = false;
      var keepConnected = false;
      try {
        final canReuseWarm = attempt == 1 &&
            _warmManager != null &&
            _warmDeviceKey == deviceKey &&
            _warmUntil != null &&
            DateTime.now().isBefore(_warmUntil!) &&
            _warmManager!.isConnected;

        if (canReuseWarm) {
          manager = _warmManager!;
          usingWarmManager = true;
        } else {
          manager = PrinterManager();
          await manager.connect(device, timeout: const Duration(seconds: 12));
        }

        await onConnected(manager);
        if (usingWarmManager) {
          _warmUntil = DateTime.now().add(_warmConnectionTtl);
          _scheduleWarmDispose();
        } else {
          await _promoteWarmManager(manager, deviceKey);
          keepConnected = true;
        }
        return null;
      } catch (e) {
        lastError = e;
        if (usingWarmManager) {
          await _disposeWarmManager();
        }
        if (attempt < maxAttempts) {
          await Future<void>.delayed(Duration(milliseconds: 350 * attempt));
        }
      } finally {
        if (!usingWarmManager && !keepConnected && manager != null) {
          await manager.dispose();
        }
      }
    }
    return _friendlyPrintError(lastError ?? 'Unknown printing error');
  }

  static Future<String?> _acquireCrossDevicePrintLock({
    required String orgId,
    Duration waitMax = const Duration(seconds: 20),
    Duration leaseTtl = const Duration(seconds: 30),
  }) async {
    final fs = OrgFirestoreService.instance;
    final start = DateTime.now();
    while (DateTime.now().difference(start) < waitMax) {
      try {
        final ok = await fs.tryAcquirePrinterLock(
          orgId: orgId,
          holderId: _instanceId,
          ttl: leaseTtl,
        );
        if (ok) return null;
      } catch (_) {
        // Fail-open: if lock infra is unavailable (e.g., Firestore rules),
        // do not block local printing.
        return null;
      }
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }
    return 'Another phone is printing right now. Please wait and try again.';
  }

  /// Returns an error message, or null on success.
  static Future<String?> printTestReceipt({
    required PrinterDevice device,
    required int paperMm,
    String? orgId,
  }) async {
    if (kIsWeb) {
      return 'Bluetooth thermal printing is not available in the browser.';
    }

    return _enqueuePrintJob(() {
      return _withOptionalCrossDeviceLock(orgId, () {
        return _runPrintWithReconnect(
          device: device,
          onConnected: (manager) async {
            final paper = paperSizeFromMm(paperMm);
            final ticket = await Ticket.create(paper);
            ticket.setGlobalFont(FontType.fontA);
            ticket.text(
              'POS TEST',
              style: const PrintTextStyle(bold: true),
              align: PrintAlign.center,
            );
            ticket.text(
              'EC Wholesaler',
              align: PrintAlign.center,
            );
            ticket.text(
              DateTime.now().toLocal().toString().substring(0, 19),
              align: PrintAlign.center,
              linesAfter: 1,
            );
            ticket.text(
              '58mm / 80mm ESC/POS',
              align: PrintAlign.center,
            );
            ticket.feed(2);
            ticket.cut();
            await manager.printTicket(ticket);
          },
        );
      });
    });
  }

  static const _noPrinterMsg =
      'No Bluetooth printer saved. Open Profile → POS thermal printer, add your printer, then Save.';

  /// Loads saved device + paper width from preferences.
  static Future<({PrinterDevice device, int paperMm})?> loadSavedPrinter() async {
    if (_savedPrinterCache != null) return _savedPrinterCache;
    final raw = await loadRaw();
    if (raw == null) return null;
    final devMap = raw['device'];
    final device = deviceFromMap(
      devMap is Map<String, dynamic> ? devMap : null,
    );
    if (device == null) return null;
    final pm = raw['paperMm'];
    final paperMm = pm is int ? pm : int.tryParse('$pm') ?? 58;
    _savedPrinterCache = (device: device, paperMm: paperMm);
    return _savedPrinterCache;
  }

  /// Prints an order receipt over Bluetooth/BLE using saved POS settings.
  /// Returns null on success, or an error message.
  static Future<String?> printOrderReceipt(OrderModel order, {String? orgId}) async {
    if (kIsWeb) {
      return 'Bluetooth thermal printing is not available in the browser.';
    }
    return _enqueuePrintJob(() async {
      final saved = await loadSavedPrinter();
      if (saved == null) return _noPrinterMsg;
      return _withOptionalCrossDeviceLock(orgId, () {
        return _runPrintWithReconnect(
          device: saved.device,
          onConnected: (manager) async {
            final paper = paperSizeFromMm(saved.paperMm);
            final ticket = await Ticket.create(paper);
            final mcl = paper.charsPerLine(FontType.fontA);
            ticket.setGlobalFont(FontType.fontA);

            ticket.text(
              'EC Wholesaler',
              style: const PrintTextStyle(bold: true),
              align: PrintAlign.center,
            );
            ticket.text(
              'ORDER RECEIPT',
              align: PrintAlign.center,
              linesAfter: 1,
            );
            ticket.text(
              DateFormat('yyyy-MM-dd HH:mm').format(order.createdAt.toLocal()),
              align: PrintAlign.center,
            );
            ticket.text(
              'Order #${order.id}',
              align: PrintAlign.center,
              linesAfter: 1,
            );
            ticket.separator(char: '-', linesAfter: 1);

            for (final item in order.items) {
              ticket.text(
                item.product.name,
                maxCharsPerLine: mcl,
              );
              ticket.row(
                [
                  PrintColumn(
                    text: ' ${item.quantity} x ${_printMoney(item.product.price)}',
                    flex: 3,
                    align: PrintAlign.left,
                  ),
                  PrintColumn(
                    text: _printMoney(item.subtotal),
                    flex: 2,
                    align: PrintAlign.right,
                    style: const PrintTextStyle(bold: true),
                  ),
                ],
                columnGap: 0,
              );
              ticket.emptyLines(1);
            }

            ticket.separator(char: '=', linesAfter: 1);
            ticket.row(
              [
                PrintColumn(
                  text: 'TOTAL',
                  flex: 3,
                  style: const PrintTextStyle(bold: true),
                ),
                PrintColumn(
                  text: _printMoney(order.totalAmount),
                  flex: 2,
                  align: PrintAlign.right,
                  style: const PrintTextStyle(bold: true),
                ),
              ],
            );
            ticket.row(
              [
                PrintColumn(text: 'Cash', flex: 3),
                PrintColumn(
                  text: _printMoney(order.cashReceived),
                  flex: 2,
                  align: PrintAlign.right,
                ),
              ],
            );
            ticket.row(
              [
                PrintColumn(text: 'Change', flex: 3),
                PrintColumn(
                  text: _printMoney(order.change),
                  flex: 2,
                  align: PrintAlign.right,
                ),
              ],
            );
            ticket.separator(char: '-', linesAfter: 1);
            ticket.text(
              'Thank you!',
              align: PrintAlign.center,
            );
            ticket.text(
              '*** Customer copy ***',
              align: PrintAlign.center,
              linesAfter: 1,
            );
            ticket.feed(2);
            ticket.cut();
            await manager.printTicket(ticket);
          },
        );
      });
    });
  }

  static Future<String?> printBarberDetailsReceipt({
    required String barberName,
    required int totalCuts,
    required double sharePerCut,
    required double totalBorrowed,
    required double netIncome,
    required List<({int count, DateTime createdAt})> cutSessions,
    required List<({String note, double amount, DateTime createdAt})> deductions,
    required List<({DateTime timeIn, DateTime? timeOut})> attendanceLogs,
    String? orgId,
  }) async {
    if (kIsWeb) {
      return 'Bluetooth thermal printing is not available in the browser.';
    }
    return _enqueuePrintJob(() async {
      final saved = await loadSavedPrinter();
      if (saved == null) return _noPrinterMsg;
      return _withOptionalCrossDeviceLock(orgId, () {
        return _runPrintWithReconnect(
          device: saved.device,
          onConnected: (manager) async {
            final paper = paperSizeFromMm(saved.paperMm);
            final ticket = await Ticket.create(paper);
            final mcl = paper.charsPerLine(FontType.fontA);
            ticket.setGlobalFont(FontType.fontA);

            ticket.text(
              'BARBER DETAILS',
              style: const PrintTextStyle(bold: true),
              align: PrintAlign.center,
            );
            ticket.text(
              barberName,
              align: PrintAlign.center,
              linesAfter: 1,
            );
            ticket.text(
              DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
              align: PrintAlign.center,
            );
            ticket.separator(char: '-', linesAfter: 1);
            ticket.text('Total cuts: $totalCuts');
            ticket.text('Share/cut: ${_printMoney(sharePerCut)}');
            ticket.text('Gross: ${_printMoney(totalCuts * sharePerCut)}');
            ticket.text('Borrowed: ${_printMoney(totalBorrowed)}');
            ticket.text(
              'Net: ${_printMoney(netIncome)}',
              style: const PrintTextStyle(bold: true),
              linesAfter: 1,
            );
            ticket.separator(char: '-', linesAfter: 1);
            ticket.text('CUT SESSIONS', style: const PrintTextStyle(bold: true));
            if (cutSessions.isEmpty) {
              ticket.text('No cut sessions recorded.');
            } else {
              for (final s in cutSessions) {
                ticket.text(
                  '${DateFormat('MM/dd HH:mm').format(s.createdAt)}  +${s.count}',
                  maxCharsPerLine: mcl,
                );
              }
            }
            ticket.separator(char: '-', linesAfter: 1);
            ticket.text('TIME LOGS', style: const PrintTextStyle(bold: true));
            if (attendanceLogs.isEmpty) {
              ticket.text('No time in/out records.');
            } else {
              for (final t in attendanceLogs) {
                final inTxt = DateFormat('MM/dd HH:mm').format(t.timeIn);
                final outTxt = t.timeOut == null
                    ? 'IN PROGRESS'
                    : DateFormat('MM/dd HH:mm').format(t.timeOut!);
                ticket.text(
                  'IN $inTxt',
                  maxCharsPerLine: mcl,
                );
                ticket.text(
                  'OUT $outTxt',
                  maxCharsPerLine: mcl,
                  linesAfter: 1,
                );
              }
            }
            ticket.separator(char: '-', linesAfter: 1);
            ticket.text('BORROWED', style: const PrintTextStyle(bold: true));
            if (deductions.isEmpty) {
              ticket.text('No borrowed entries.');
            } else {
              for (final d in deductions) {
                ticket.text(
                  '${DateFormat('MM/dd HH:mm').format(d.createdAt)} ${d.note}',
                  maxCharsPerLine: mcl,
                );
                ticket.text(
                  _printMoney(d.amount),
                  align: PrintAlign.right,
                  linesAfter: 1,
                );
              }
            }
            ticket.feed(2);
            ticket.cut();
            await manager.printTicket(ticket);
          },
        );
      });
    });
  }

  static Future<String?> _withOptionalCrossDeviceLock(
    String? orgId,
    Future<String?> Function() action,
  ) async {
    if (orgId == null || orgId.isEmpty) return action();
    final acquireErr = await _acquireCrossDevicePrintLock(orgId: orgId);
    if (acquireErr != null) return acquireErr;
    try {
      return await action();
    } finally {
      // Drop the Bluetooth connection BEFORE releasing the lock so the next
      // device can immediately pair with the printer without hitting a
      // "device busy / already connected" error.
      await _disposeWarmManager();
      try {
        await OrgFirestoreService.instance.releasePrinterLock(
          orgId: orgId,
          holderId: _instanceId,
        );
      } catch (_) {
        // Best-effort cleanup only.
      }
    }
  }
}
