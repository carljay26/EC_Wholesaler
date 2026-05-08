// lib/views/profile/printer_settings_screen.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:unified_esc_pos_printer/unified_esc_pos_printer.dart';

import '../../providers/providers.dart';
import '../../services/pos_printer_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_widgets.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  bool _loading = true;
  bool _saving = false;
  int _paperMm = 58;
  Map<String, dynamic>? _deviceMap;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await PosPrinterService.loadRaw();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (raw != null) {
        final pm = raw['paperMm'];
        _paperMm = pm is int ? pm : int.tryParse('$pm') ?? 58;
        if (_paperMm != 58 && _paperMm != 80) _paperMm = 58;
        final dev = raw['device'];
        _deviceMap = dev is Map<String, dynamic> ? dev : null;
      }
    });
  }

  Future<bool> _ensureBtPermissions() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final s = await Permission.bluetooth.request();
      return s.isGranted;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      await Permission.locationWhenInUse.request();
      final scan = await Permission.bluetoothScan.request();
      final connect = await Permission.bluetoothConnect.request();
      return scan.isGranted && connect.isGranted;
    }
    return true;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await PosPrinterService.saveRaw({
        'paperMm': _paperMm,
        if (_deviceMap != null) 'device': _deviceMap,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Printer settings saved'),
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

  Future<void> _printTest() async {
    final device = PosPrinterService.deviceFromMap(_deviceMap);
    if (device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add and save a printer first.')),
      );
      return;
    }
    final orgId = context.read<AuthProvider>().orgId;
    final err = await PosPrinterService.printTestReceipt(
      device: device,
      paperMm: _paperMm,
      orgId: orgId,
    );
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Test sent to printer'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _deletePrinter() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Remove printer?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'This clears the saved Bluetooth printer. Paper width stays until you change it.',
          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deviceMap = null);
    await PosPrinterService.saveRaw({'paperMm': _paperMm});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Printer removed'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _addPrinter() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Use the Android or desktop app for Bluetooth thermal printers.',
          ),
        ),
      );
      return;
    }
    final granted = await _ensureBtPermissions();
    if (!granted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bluetooth permissions are required to scan.'),
        ),
      );
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _BluetoothScanSheet(
        onPick: (PrinterDevice d) {
          final map = PosPrinterService.deviceToMap(d);
          if (map != null) {
            setState(() => _deviceMap = map);
          }
          Navigator.pop(ctx);
        },
      ),
    );
  }

  String _deviceSummary() {
    final m = _deviceMap;
    if (m == null) return 'No printer selected';
    final kind = m['kind'] == 'ble' ? 'Bluetooth LE' : 'Bluetooth (SPP)';
    final name = m['name'] as String? ?? 'Printer';
    final id = m['kind'] == 'ble'
        ? (m['deviceId'] as String? ?? '')
        : (m['address'] as String? ?? '');
    return '$name\n$kind · $id';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'POS printer',
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (!kIsWeb)
            TextButton(
              onPressed: (_loading || _saving) ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'Save',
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
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (kIsWeb)
                    AppCard(
                      child: Text(
                        'Bluetooth ESC/POS thermal printers are not supported in web builds. '
                        'Run the app on Android (recommended for classic SPP printers) or use a BLE-capable desktop build.',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bluetooth printer',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _deviceSummary(),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Paper width',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<int>(
                            segments: const [
                              ButtonSegment(
                                value: 58,
                                label: Text('58 mm'),
                              ),
                              ButtonSegment(
                                value: 80,
                                label: Text('80 mm'),
                              ),
                            ],
                            selected: {_paperMm},
                            onSelectionChanged: (s) {
                              setState(() => _paperMm = s.first);
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'ESC/POS layout uses this width for line breaks and images.',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _addPrinter,
                      icon: const Icon(Icons.bluetooth_searching_rounded),
                      label: const Text('Add Bluetooth printer'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _printTest,
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('Print test'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _deviceMap == null ? null : _deletePrinter,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete printer'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _BluetoothScanSheet extends StatefulWidget {
  const _BluetoothScanSheet({required this.onPick});

  final void Function(PrinterDevice device) onPick;

  @override
  State<_BluetoothScanSheet> createState() => _BluetoothScanSheetState();
}

class _BluetoothScanSheetState extends State<_BluetoothScanSheet> {
  String? _error;
  List<PrinterDevice> _devices = [];
  bool _scanning = true;

  @override
  void initState() {
    super.initState();
    _runScan();
  }

  Future<void> _runScan() async {
    final manager = PrinterManager();
    try {
      final list = await manager.scanPrinters(
        timeout: const Duration(seconds: 12),
        types: {
          PrinterConnectionType.bluetooth,
          PrinterConnectionType.ble,
        },
      );
      if (mounted) {
        setState(() {
          _devices = list;
          _scanning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _scanning = false;
        });
      }
    } finally {
      await manager.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nearby printers',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Classic Bluetooth (SPP) is mainly supported on Android. '
              'Many portable POS units use BLE — both are scanned.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            if (_scanning)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(
                _error!,
                style: GoogleFonts.poppins(fontSize: 13, color: AppColors.error),
              )
            else if (_devices.isEmpty)
              Text(
                'No Bluetooth printers found. Pair the device in system settings, power it on, and try again.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              )
            else
              SizedBox(
                height: 320,
                child: ListView.builder(
                  itemCount: _devices.length,
                  itemBuilder: (_, i) {
                    final d = _devices[i];
                    final sub = _deviceSubtitle(d);
                    return ListTile(
                      title: Text(
                        d.name,
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        sub,
                        style: GoogleFonts.poppins(fontSize: 11),
                      ),
                      onTap: () => widget.onPick(d),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _deviceSubtitle(PrinterDevice d) {
    if (d is BlePrinterDevice) return 'BLE · ${d.deviceId}';
    if (d is BluetoothPrinterDevice) return 'SPP · ${d.address}';
    return d.connectionType.name;
  }
}
