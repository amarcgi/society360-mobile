import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';


import '../../../core/shared/widgets/app_loader.dart';
import '../../../core/shared/widgets/app_snackbar.dart';
import '../../../core/theme/AppColors.dart';
import '../../../injection.dart';
import '../dashboard/model/society_dashboard_details_store.dart';
import 'bloc/accounting_bloc.dart';
import 'bloc/accounting_event.dart';
import 'bloc/accounting_state.dart';

import 'model/flatStatementResponse.dart';
import 'model/flatStatementTransaction.dart';

class StatementScreen extends StatefulWidget {
  final AccountingBloc accountingBloc;

  const StatementScreen({
    super.key,
    required this.accountingBloc,
  });

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  String _selectedDateFilter = 'ALL'; // ALL, MONTH, YEAR, CUSTOM
  String _selectedEntryType = 'ALL'; // ALL, DEBIT, CREDIT
  DateTimeRange? _customDateRange;

  final Set<String> _selectedKeys = {};
  bool _isInitializedForCurrentList = false;
  String _lastListSignature = '';

  @override
  void initState() {
    super.initState();
    _queryStatementForCurrentFilter();
  }

  @override
  void dispose() {
    hideOverlayLoader();
    super.dispose();
  }

  String _formatApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  String _formatDisplayDate(DateTime? date) {
    if (date == null) return 'N/A';
    return DateFormat('dd/MM/yyyy').format(date);
  }

  DateTime? _resolveTxDate(FlatStatementTransaction tx) {
    if (tx.transactionDate != null) return tx.transactionDate;
    if (tx.paidAt != null) return tx.paidAt;
    if (tx.invoiceGeneratedAt != null) return tx.invoiceGeneratedAt;
    if (tx.dueDate != null && tx.dueDate!.trim().isNotEmpty) {
      return DateTime.tryParse(tx.dueDate!);
    }
    if (tx.createdAt != null && tx.createdAt!.trim().isNotEmpty) {
      return DateTime.tryParse(tx.createdAt!);
    }
    return null;
  }

  double _resolveTxAmount(FlatStatementTransaction tx) {
    final entryType = (tx.accountingEntryType ?? '').toUpperCase();
    if (entryType == 'CREDIT') {
      return tx.paidAmount ?? tx.creditAdjustmentAmount ?? tx.dueAmount ?? 0.0;
    }
    return tx.dueAmount ?? tx.paidAmount ?? 0.0;
  }

  String _txKey(FlatStatementTransaction tx, int index) {
    return '${tx.transactionType ?? 'tx'}_${tx.invoiceId ?? tx.paymentId ?? tx.creditAdjustmentId ?? tx.invoiceNumber ?? index}_$index';
  }

  void _queryStatementForCurrentFilter() {
    final details = sl<SocietyDashboardDetailsStore>().details;
    if (details == null) return;

    final now = DateTime.now();
    String? fromDate;
    String? toDate;

    if (_selectedDateFilter == 'MONTH') {
      fromDate = _formatApiDate(DateTime(now.year, now.month, 1));
      toDate = _formatApiDate(DateTime(now.year, now.month + 1, 0));
    } else if (_selectedDateFilter == 'YEAR') {
      fromDate = _formatApiDate(DateTime(now.year, 1, 1));
      toDate = _formatApiDate(DateTime(now.year, 12, 31));
    } else if (_selectedDateFilter == 'CUSTOM' && _customDateRange != null) {
      fromDate = _formatApiDate(_customDateRange!.start);
      toDate = _formatApiDate(_customDateRange!.end);
    }

    _isInitializedForCurrentList = false;
    _selectedKeys.clear();

    widget.accountingBloc.add(
      LoadStatement(
        flatId: details.flatId.toString(),
        societyId: details.societyId,
        buildingId: details.buildingId.toString(),
        fromDate: fromDate,
        toDate: toDate,
      ),
    );
  }

  List<FlatStatementTransaction> _applyLocalFilters(
      List<FlatStatementTransaction> source,
      ) {
    final now = DateTime.now();

    return source.where((tx) {
      final entryType = (tx.accountingEntryType ?? '').toUpperCase();
      if (_selectedEntryType != 'ALL' && entryType != _selectedEntryType) {
        return false;
      }

      final txDate = _resolveTxDate(tx);
      if (_selectedDateFilter == 'MONTH') {
        if (txDate == null) return false;
        return txDate.year == now.year && txDate.month == now.month;
      }

      if (_selectedDateFilter == 'YEAR') {
        if (txDate == null) return false;
        return txDate.year == now.year;
      }

      if (_selectedDateFilter == 'CUSTOM' && _customDateRange != null) {
        if (txDate == null) return false;
        final dayOnly = DateTime(txDate.year, txDate.month, txDate.day);
        final startOnly = DateTime(
          _customDateRange!.start.year,
          _customDateRange!.start.month,
          _customDateRange!.start.day,
        );
        final endOnly = DateTime(
          _customDateRange!.end.year,
          _customDateRange!.end.month,
          _customDateRange!.end.day,
        );
        return !dayOnly.isBefore(startOnly) && !dayOnly.isAfter(endOnly);
      }

      return true;
    }).toList();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _customDateRange,
    );
    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _selectedDateFilter = 'CUSTOM';
      });
      _queryStatementForCurrentFilter();
    }
  }

  String _escapeCsv(String? input) {
    final text = (input ?? '').replaceAll('"', '""');
    return '"$text"';
  }

  Future<void> _exportStatementCsv(
      FlatStatementResponse statement,
      List<FlatStatementTransaction> rowsToExport,
      ) async {
    if (rowsToExport.isEmpty) {
      AppSnackbar.error(context, 'No statement rows to export.');
      return;
    }

    final buffer = StringBuffer()
      ..writeln(
        'Date,Invoice Number,Type,Entry Type,Status,Amount,Reference,Description',
      );

    for (final tx in rowsToExport) {
      final isCredit = (tx.accountingEntryType ?? '').toUpperCase() == 'CREDIT';
      final amt = _resolveTxAmount(tx);
      final signedAmt = '${isCredit ? '+' : '-'}${amt.toStringAsFixed(2)}';

      buffer.writeln([
        _escapeCsv(_formatDisplayDate(_resolveTxDate(tx))),
        _escapeCsv(tx.invoiceNumber ?? 'N/A'),
        _escapeCsv(tx.invoiceType ?? tx.transactionType ?? 'Transaction'),
        _escapeCsv(tx.accountingEntryType ?? 'DEBIT'),
        _escapeCsv(tx.invoiceStatus ?? tx.paymentStatus ?? ''),
        _escapeCsv(signedAmt),
        _escapeCsv(tx.transactionReference ?? ''),
        _escapeCsv(tx.description ?? tx.notes ?? ''),
      ].join(','));
    }

    final fileName =
        'Society360_Statement_B${statement.buildingId}_F${statement.flatId}_${_formatApiDate(DateTime.now())}.csv';

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: buffer.toString(),
          subject: fileName,
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: buffer.toString()));
      if (mounted) {
        AppSnackbar.error(
          context,
          'Share unavailable; CSV copied to clipboard.',
        );
      }
    }
  }

  void _showTransactionDetails(
      BuildContext context,
      FlatStatementTransaction tx,
      ) {
    final isCredit = (tx.accountingEntryType ?? '').toUpperCase() == 'CREDIT';
    final amount = _resolveTxAmount(tx);
    final date = _resolveTxDate(tx);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        tx.invoiceType ?? tx.transactionType ?? 'Transaction',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${isCredit ? '+' : '-'} ₹${amount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isCredit ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Transaction Type: ${tx.transactionType ?? 'N/A'} • ${tx.accountingEntryType ?? 'N/A'}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                _detailRow('Invoice Number', tx.invoiceNumber ?? 'N/A'),
                _detailRow('Status', tx.invoiceStatus ?? tx.paymentStatus ?? 'N/A'),
                _detailRow('Date', _formatDisplayDate(date)),
                _detailRow('Due Date', _formatDateString(tx.dueDate)),
                _detailRow('Billing Month', tx.billingMonth ?? 'N/A'),
                if (tx.paymentMethod != null && tx.paymentMethod!.isNotEmpty)
                  _detailRow('Payment Method', tx.paymentMethod!),
                if (tx.transactionReference != null &&
                    tx.transactionReference!.isNotEmpty)
                  _detailRow('Reference', tx.transactionReference!),
                if (tx.paidBy != null && tx.paidBy!.isNotEmpty)
                  _detailRow('Paid By', tx.paidBy!),
                if (tx.issuedBy != null && tx.issuedBy!.isNotEmpty)
                  _detailRow('Issued By', tx.issuedBy!),
                if (tx.creditIssueReason != null &&
                    tx.creditIssueReason!.isNotEmpty)
                  _detailRow('Credit Reason', tx.creditIssueReason!),
                if (tx.penaltyReason != null && tx.penaltyReason!.isNotEmpty)
                  _detailRow('Penalty Reason', tx.penaltyReason!),
                if ((tx.description ?? tx.notes ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Description / Notes',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (tx.description ?? tx.notes)!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('CLOSE'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDateString(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return 'N/A';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return DateFormat('dd/MM/yyyy').format(parsed);
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AccountingBloc, AccountingState>(
      bloc: widget.accountingBloc,
      listenWhen: (previous, current) =>
      previous.status != current.status ||
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        if (state.status == AccountingStatus.loading ||
            state.status == AccountingStatus.initial) {
          showOverlayLoader(context, message: 'Loading Statement...');
        } else {
          hideOverlayLoader();
        }

        if (state.status == AccountingStatus.failure &&
            state.errorMessage != null) {
          AppSnackbar.error(context, state.errorMessage!);
        }
      },
      buildWhen: (previous, current) =>
      previous.status != current.status ||
          previous.statements != current.statements ||
          previous.errorMessage != current.errorMessage,
      builder: (context, state) {
        final statement = state.statements;
        final filtered = _applyLocalFilters(statement.transactions);

        final signature =
            '${_selectedDateFilter}_${_selectedEntryType}_${filtered.length}';
        if (signature != _lastListSignature) {
          _lastListSignature = signature;
          _isInitializedForCurrentList = false;
        }

        if (!_isInitializedForCurrentList) {
          _selectedKeys
            ..clear()
            ..addAll(
              List.generate(filtered.length, (i) => _txKey(filtered[i], i)),
            );
          _isInitializedForCurrentList = true;
        }

        final bool isAllSelected =
            filtered.isNotEmpty && _selectedKeys.length == filtered.length;

        double selectedDebit = 0.0;
        double selectedCredit = 0.0;
        final List<FlatStatementTransaction> selectedRows = [];

        for (int i = 0; i < filtered.length; i++) {
          final tx = filtered[i];
          if (_selectedKeys.contains(_txKey(tx, i))) {
            selectedRows.add(tx);
            final amt = _resolveTxAmount(tx);
            if ((tx.accountingEntryType ?? '').toUpperCase() == 'CREDIT') {
              selectedCredit += amt;
            } else {
              selectedDebit += amt;
            }
          }
        }
        final double selectedNet = selectedDebit - selectedCredit;
        final rowsForExport = selectedRows.isNotEmpty ? selectedRows : filtered;

        return Column(
          children: [
            // Summary Banner Adjusted by Filter & Selection
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F2D52),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SELECTED NET STATEMENT',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '${_selectedKeys.length}/${filtered.length} selected',
                            style: const TextStyle(
                              color: Color(0xFF00C2CB),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () =>
                                _exportStatementCsv(statement, rowsForExport),
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.download_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹${selectedNet.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Debits: ₹${selectedDebit.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Credits: ₹${selectedCredit.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.lightGreenAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Period Filter Chips
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: ['ALL', 'MONTH', 'YEAR', 'CUSTOM'].map((filter) {
                  return ChoiceChip(
                    label: Text(filter),
                    selected: _selectedDateFilter == filter,
                    selectedColor: const Color(0xFF00C2CB).withOpacity(0.25),
                    onSelected: (_) {
                      if (filter == 'CUSTOM') {
                        _pickDateRange();
                      } else {
                        setState(() => _selectedDateFilter = filter);
                        _queryStatementForCurrentFilter();
                      }
                    },
                  );
                }).toList(),
              ),
            ),

            // Debit / Credit Filter Row + Select/Deselect All
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: ['ALL', 'DEBIT', 'CREDIT'].map((type) {
                      final isActive = _selectedEntryType == type;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(
                            type,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: isActive,
                          onSelected: (_) {
                            setState(() => _selectedEntryType = type);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  TextButton.icon(
                    onPressed: filtered.isEmpty
                        ? null
                        : () {
                      setState(() {
                        if (isAllSelected) {
                          _selectedKeys.clear();
                        } else {
                          _selectedKeys
                            ..clear()
                            ..addAll(
                              List.generate(
                                filtered.length,
                                    (i) => _txKey(filtered[i], i),
                              ),
                            );
                        }
                      });
                    },
                    icon: Icon(
                      isAllSelected ? Icons.deselect : Icons.select_all,
                      size: 16,
                    ),
                    label: Text(
                      isAllSelected ? 'Deselect' : 'Select All',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            if (_selectedDateFilter == 'CUSTOM' && _customDateRange != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Range: ${_formatDisplayDate(_customDateRange!.start)} - ${_formatDisplayDate(_customDateRange!.end)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => _queryStatementForCurrentFilter(),
                child: filtered.isEmpty
                    ? ListView(
                  children: const [
                    SizedBox(height: 80),
                    Center(
                      child: Text(
                        'No statement entries match the selected filter.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                )
                    : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final tx = filtered[index];
                    final key = _txKey(tx, index);
                    final isSelected = _selectedKeys.contains(key);
                    final isCredit =
                        (tx.accountingEntryType ?? '').toUpperCase() ==
                            'CREDIT';
                    final amount = _resolveTxAmount(tx);
                    final date = _resolveTxDate(tx);
                    final title = tx.invoiceType ??
                        tx.transactionType ??
                        'Transaction';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedKeys.remove(key);
                            } else {
                              _selectedKeys.add(key);
                            }
                          });
                        },
                        onLongPress: () =>
                            _showTransactionDetails(context, tx),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        title: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              'Date: ${_formatDisplayDate(date)}',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              'Inv: ${tx.invoiceNumber ?? 'N/A'} • ${tx.transactionType ?? ''}',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              'Type: ${isCredit ? 'Credit' : 'Debit'} (${tx.invoiceStatus ?? tx.paymentStatus ?? ''})',
                              style: TextStyle(
                                color: isCredit ? Colors.green : Colors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${isCredit ? '+' : '-'} ₹${amount.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: isCredit ? Colors.green : Colors.red,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.info_outline,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () =>
                                  _showTransactionDetails(context, tx),
                            ),
                            Checkbox(
                              value: isSelected,
                              activeColor: const Color(0xFF0F2D52),
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedKeys.add(key);
                                  } else {
                                    _selectedKeys.remove(key);
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}