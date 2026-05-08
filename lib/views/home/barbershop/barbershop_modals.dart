import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../providers/providers.dart';
import '../../../services/pos_printer_service.dart';
import '../../../utils/app_theme.dart';
import '../../../utils/currency_format.dart';

/// Cuts / barber row: choose add cut or cash advance.
Future<void> showBarberCutCashModal(BuildContext context, BarberRecord b) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _BarberCutCashDialog(b: b),
  );
}

class _BarberCutCashDialog extends StatefulWidget {
  const _BarberCutCashDialog({required this.b});
  final BarberRecord b;

  @override
  State<_BarberCutCashDialog> createState() => _BarberCutCashDialogState();
}

class _BarberCutCashDialogState extends State<_BarberCutCashDialog> {
  _Panel _open = _Panel.none;
  final _cutCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  final _allowanceAmtCtrl = TextEditingController();
  String _cutType = 'regular';

  @override
  void initState() {
    super.initState();
    _cutCtrl.text = '1';
    _cutType = widget.b.resolvedCurrentCutType == 'ot' ? 'ot' : 'regular';
  }

  @override
  void dispose() {
    _cutCtrl.dispose();
    _noteCtrl.dispose();
    _amtCtrl.dispose();
    _allowanceAmtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                b.name,
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => setState(() {
                  _open = _open == _Panel.cut ? _Panel.none : _Panel.cut;
                }),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(42),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Add Cut',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (_open == _Panel.cut) ...[
                const SizedBox(height: 10),
                Text(
                  'Add Cut',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _cutCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'How many cuts',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                      value: 'regular',
                      label: Text('Not OT'),
                    ),
                    ButtonSegment<String>(
                      value: 'ot',
                      label: Text('OT'),
                    ),
                  ],
                  selected: {_cutType},
                  onSelectionChanged: (v) {
                    setState(() => _cutType = v.first);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _open = _Panel.none),
                      child: Text('Cancel', style: GoogleFonts.poppins()),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final n = int.tryParse(_cutCtrl.text.trim());
                        if (n == null || n <= 0) return;
                        await context.read<BarbershopProvider>().addCutSession(
                              b.id,
                              n,
                              type: _cutType,
                            );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Text('Add', style: GoogleFonts.poppins()),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              ElevatedButton(
                onPressed: () => setState(() {
                  _open = _open == _Panel.advance ? _Panel.none : _Panel.advance;
                }),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(42),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Cash Advance',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ElevatedButton(
                onPressed: () => setState(() {
                  _open = _open == _Panel.allowance ? _Panel.none : _Panel.allowance;
                }),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(42),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Allowance',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (_open == _Panel.allowance) ...[
                const SizedBox(height: 10),
                Text(
                  'Allowance',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _allowanceAmtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _open = _Panel.none),
                      child: Text('Cancel', style: GoogleFonts.poppins()),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final a = double.tryParse(_allowanceAmtCtrl.text.trim());
                        if (a == null || a <= 0) return;
                        await context.read<BarbershopProvider>().addDeduction(
                              b.id,
                              note: 'Allowance',
                              amount: a,
                            );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Text('Add', style: GoogleFonts.poppins()),
                    ),
                  ],
                ),
              ],
              if (_open == _Panel.advance) ...[
                const SizedBox(height: 10),
                Text(
                  'Cash Advance',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Note',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _open = _Panel.none),
                      child: Text('Cancel', style: GoogleFonts.poppins()),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final note = _noteCtrl.text.trim();
                        final a = double.tryParse(_amtCtrl.text.trim());
                        if (note.isEmpty || a == null || a <= 0) return;
                        await context.read<BarbershopProvider>().addDeduction(
                              b.id,
                              note: note,
                              amount: a,
                            );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Text('Add', style: GoogleFonts.poppins()),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _Panel { none, cut, advance, allowance }

Future<void> showEditHaircutPriceDialog(BuildContext context) async {
  final p = context.read<BarbershopProvider>();
  final ctrl = TextEditingController(text: p.haircutPrice.toStringAsFixed(2));
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Haircut price', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
      content: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Amount (all barbers)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            final v = double.tryParse(ctrl.text.trim());
            if (v == null || v < 0) return;
            await p.setHaircutPrice(v);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Future<void> showAddBarberDialog(BuildContext context) async {
  final p = context.read<BarbershopProvider>();
  final nameCtrl = TextEditingController();
  final shareCtrl = TextEditingController(text: p.haircutPrice.toStringAsFixed(2));
  final overtimeCtrl = TextEditingController(text: '0');
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Add barber', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: "Barber's name"),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: shareCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Share per head'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: overtimeCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Overtime'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            final name = nameCtrl.text.trim();
            final share = double.tryParse(shareCtrl.text.trim());
            final overtime = double.tryParse(overtimeCtrl.text.trim());
            if (name.isEmpty || share == null || share < 0) return;
            if (overtime == null || overtime < 0) return;
            await p.addBarber(
              name,
              sharePerCut: share,
              overtimeRate: overtime,
            );
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

Future<void> showEditBarberDialog(BuildContext context, BarberRecord b) async {
  final p = context.read<BarbershopProvider>();
  final nameCtrl = TextEditingController(text: b.name);
  final shareCtrl = TextEditingController(text: b.sharePerCut.toStringAsFixed(2));
  final overtimeCtrl = TextEditingController(text: b.overtimeRate.toStringAsFixed(2));
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Edit barber', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: "Barber's name"),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: shareCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Share per head'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: overtimeCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Overtime'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            final name = nameCtrl.text.trim();
            final share = double.tryParse(shareCtrl.text.trim());
            final overtime = double.tryParse(overtimeCtrl.text.trim());
            if (name.isEmpty || share == null || share < 0) return;
            if (overtime == null || overtime < 0) return;
            await p.updateBarber(BarberRecord(
              id: b.id,
              name: name,
              cutCount: b.cutCount,
              sharePerCut: share,
              overtimeRate: overtime,
              currentCutType: b.resolvedCurrentCutType,
              deductions: b.deductions,
              cutSessions: b.cutSessions,
              timeLogs: b.timeLogs,
            ));
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Future<void> printBarberDetails(BuildContext context, BarberRecord b) async {
  final auth = context.read<AuthProvider>();
  final msg = await PosPrinterService.printBarberDetailsReceipt(
    barberName: b.name,
    totalCuts: b.totalCuts(),
    sharePerCut: b.sharePerCut,
    totalBorrowed: b.totalDeductions(),
    netIncome: b.netIncome(),
    cutSessions: b.cutSessions
        .map((s) => (count: s.count, createdAt: s.createdAt))
        .toList(),
    deductions: b.deductions
        .map(
          (d) => (note: d.note, amount: d.amount, createdAt: d.createdAt),
        )
        .toList(),
    attendanceLogs: b.timeLogs
        .map((t) => (timeIn: t.timeIn, timeOut: t.timeOut))
        .toList(),
    orgId: auth.orgId,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg ?? 'Sent to printer'),
      backgroundColor: msg == null ? AppColors.success : AppColors.error,
    ),
  );
}

/// Overview: full detail filtered by [filterDate] + edit cuts / advances + print.
/// [filterDate] is the day currently selected in the Overview tab (defaults to today).
Future<void> showOverviewBarberDialog(
  BuildContext context,
  BarberRecord b, {
  required DateTime filterDate,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _OverviewBarberDialog(initial: b, filterDate: filterDate),
  );
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class _OverviewBarberDialog extends StatefulWidget {
  const _OverviewBarberDialog({required this.initial, required this.filterDate});
  final BarberRecord initial;

  /// The calendar day whose data is shown in this dialog.
  final DateTime filterDate;

  @override
  State<_OverviewBarberDialog> createState() => _OverviewBarberDialogState();
}

class _OverviewBarberDialogState extends State<_OverviewBarberDialog> {
  var _editing = false;

  bool get _isToday => _isSameDay(widget.filterDate, DateTime.now());
  bool _isAllowanceNote(String note) =>
      note.trim().toLowerCase() == 'allowance';

  @override
  Widget build(BuildContext context) {
    return Consumer<BarbershopProvider>(
      builder: (context, p, _) {
        BarberRecord? found;
        for (final x in p.barbers) {
          if (x.id == widget.initial.id) {
            found = x;
            break;
          }
        }
        final b = found ?? widget.initial;

        // Filter cuts, deductions, and time logs to the selected day only.
        final dayCuts = b.cutSessions
            .where((s) => _isSameDay(s.createdAt, widget.filterDate))
            .fold<int>(0, (sum, s) => sum + s.count);
        final dayDeductions = b.deductions
            .where((d) => _isSameDay(d.createdAt, widget.filterDate))
            .toList();
        final dayAllowances = dayDeductions
            .where((d) => _isAllowanceNote(d.note))
            .toList();
        final dayCashAdvances = dayDeductions
            .where((d) => !_isAllowanceNote(d.note))
            .toList();
        final dayTimeLogs = b.timeLogs
            .where((t) => _isSameDay(t.timeIn, widget.filterDate))
            .toList();
        final dayAdvance =
            dayCashAdvances.fold<double>(0, (sum, d) => sum + d.amount);
        final dayAllowance =
            dayAllowances.fold<double>(0, (sum, d) => sum + d.amount);
        final daySessions = b.cutSessions
            .where((s) => _isSameDay(s.createdAt, widget.filterDate));
        final dayShare = daySessions.fold<double>(0, (sum, s) {
          final rate = s.resolvedType == 'ot' ? b.overtimeRate : b.sharePerCut;
          return sum + (s.count * rate);
        });
        final dayNet = dayShare - dayAdvance + dayAllowance;

        final dateLabel = DateFormat('MMMM d, yyyy').format(widget.filterDate);

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.name,
                              style: GoogleFonts.poppins(
                                  fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              dateLabel,
                              style: GoogleFonts.poppins(
                                  fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      // Only allow editing on today's data — past days are read-only.
                      if (_isToday)
                        TextButton(
                          onPressed: () => setState(() => _editing = !_editing),
                          child: Text(
                              _editing ? 'Done' : 'Edit details',
                              style: GoogleFonts.poppins()),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _row('Cuts', '$dayCuts', strong: true),
                        _row('Share', formatPhp(dayShare)),
                        _row('Cash advance', formatPhp(dayAdvance),
                            color: AppColors.error),
                        if (dayAllowance > 0)
                          _row('Allowance', formatPhp(dayAllowance),
                              color: AppColors.warning),
                        // Show live Timed In/Out status only when viewing today.
                        if (_isToday)
                          _row(
                            'Status',
                            b.isTimedIn() ? 'Timed In' : 'Timed Out',
                            color: b.isTimedIn()
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                        const Divider(),
                        _row('Net to barber', formatPhp(dayNet),
                            color: AppColors.success, strong: true),
                        if (_editing && _isToday) ...[
                          const SizedBox(height: 8),
                          Text('Cuts',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      AppColors.primary.withValues(alpha: 0.12),
                                ),
                                onPressed: () => p.adjustCutsBy(b.id, -1),
                                icon: const Icon(Icons.remove),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Text('$dayCuts',
                                    style: GoogleFonts.poppins(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700)),
                              ),
                              IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      AppColors.primary.withValues(alpha: 0.12),
                                ),
                                onPressed: () => p.adjustCutsBy(b.id, 1),
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () =>
                                  _quickCashAdvance(context, p, b),
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 18),
                              label: const Text('Add cash advance'),
                            ),
                          ),
                          Text('Cash advances today',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700)),
                          if (dayCashAdvances.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 4),
                              child: Text('None today.',
                                  style: GoogleFonts.poppins(
                                      color: AppColors.textSecondary,
                                      fontSize: 12)),
                            )
                          else
                            ...dayCashAdvances.map(
                              (d) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(d.note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    DateFormat('MMM d, y • h:mm a')
                                        .format(d.createdAt),
                                    style:
                                        GoogleFonts.poppins(fontSize: 11)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(formatPhp(d.amount),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          color: AppColors.error, size: 20),
                                      onPressed: () =>
                                          p.deleteDeduction(b.id, d.id),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (dayAllowances.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Allowances today',
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700)),
                            ...dayAllowances.map(
                              (d) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(d.note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    DateFormat('MMM d, y • h:mm a')
                                        .format(d.createdAt),
                                    style:
                                        GoogleFonts.poppins(fontSize: 11)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(formatPhp(d.amount),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          color: AppColors.error, size: 20),
                                      onPressed: () =>
                                          p.deleteDeduction(b.id, d.id),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 8),
                          Text('Time in / out',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          if (dayTimeLogs.isEmpty)
                            Text('No time records for this day.',
                                style: GoogleFonts.poppins(
                                    color: AppColors.textSecondary,
                                    fontSize: 12))
                          else
                            ...dayTimeLogs.reversed.map(
                                  (t) => Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '• IN ${DateFormat('h:mm a').format(t.timeIn)}'
                                      '  |  OUT ${t.timeOut == null ? '(still in)' : DateFormat('h:mm a').format(t.timeOut!)}',
                                      style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: AppColors.textSecondary),
                                    ),
                                  ),
                                ),
                          const SizedBox(height: 8),
                          Text('Cash advances',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          if (dayCashAdvances.isEmpty)
                            Text('No cash advance entries for this day.',
                                style: GoogleFonts.poppins(
                                    color: AppColors.textSecondary,
                                    fontSize: 12))
                          else
                            ...dayCashAdvances.map(
                              (d) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${d.note}  ${formatPhp(d.amount)}  • ${DateFormat('MMM d h:mm a').format(d.createdAt)}',
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.textSecondary),
                                ),
                              ),
                            ),
                          if (dayAllowances.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Allowances',
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            ...dayAllowances.map(
                              (d) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${d.note}  ${formatPhp(d.amount)}  • ${DateFormat('MMM d h:mm a').format(d.createdAt)}',
                                  style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.textSecondary),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            printBarberDetails(context, b);
                          },
                          icon: const Icon(Icons.print_rounded, size: 18),
                          label: const Text('Print receipt'),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close')),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _quickCashAdvance(
    BuildContext ctx,
    BarbershopProvider p,
    BarberRecord b,
  ) async {
    final n = TextEditingController();
    final a = TextEditingController();
    await showDialog<void>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: const Text('Cash advance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: n,
                decoration: const InputDecoration(labelText: 'Note')),
            const SizedBox(height: 8),
            TextField(
              controller: a,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final note = n.text.trim();
              final am = double.tryParse(a.text.trim());
              if (note.isEmpty || am == null || am <= 0) return;
              await p.addDeduction(b.id, note: note, amount: am);
              if (dctx.mounted) Navigator.pop(dctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _row(String a, String v, {Color? color, bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(a,
                style: GoogleFonts.poppins(
                    fontSize: 13, color: AppColors.textSecondary)),
          ),
          Text(
            v,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
