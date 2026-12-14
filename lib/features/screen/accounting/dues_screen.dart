import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:society360_app/features/screen/accounting/model/flatStatementTransaction.dart';
import 'package:society360_app/features/screen/accounting/payment_checkout_screen.dart';

import '../../../core/shared/widgets/app_loader.dart';
import '../../../core/shared/widgets/app_snackbar.dart';
import '../../../core/theme/AppColors.dart';
import '../../../injection.dart';
import '../dashboard/model/society_dashboard_details_store.dart';
import 'bloc/accounting_bloc.dart';
import 'bloc/accounting_event.dart';
import 'bloc/accounting_state.dart';
import 'model/flatStatementResponse.dart';
import 'model/invoice_Item.dart';
import 'package:go_router/go_router.dart';

import 'model/payment_checkout_args.dart';



class DuesScreen extends StatefulWidget {
  final AccountingBloc accountingBloc;

  const DuesScreen({
    super.key,
    required this.accountingBloc,
  });

  @override
  State<DuesScreen> createState() => _DuesScreenState();
}

class _DuesScreenState extends State<DuesScreen> {
  Set<int> _selectedIndices = {};
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _triggerLoadStatement();
  }

  void _triggerLoadStatement() {
    final details = sl<SocietyDashboardDetailsStore>().details;
    if (details != null) {
      _isInitialized = false;
      _selectedIndices = {};
      widget.accountingBloc.add(
        LoadStatement(
          flatId: details.flatId.toString(),
          societyId: details.societyId,
          buildingId: details.buildingId.toString(),
          fromDate: null,
          toDate: null,
        ),
      );
    }
  }

  @override
  void dispose() {
    hideOverlayLoader();
    super.dispose();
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
          showOverlayLoader(context, message: 'Loading Dues...');
        } else {
          hideOverlayLoader();
        }

        if (state.status == AccountingStatus.failure &&
            state.errorMessage != null) {
          AppSnackbar.error(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        final FlatStatementResponse statement = state.statements;
        final List<FlatStatementTransaction> transactions = statement.transactions;

        debugPrint(
          'status=${state.status}, txCount=${transactions.length}, '
              'outstanding=${statement.outstandingBalance}, error=${state.errorMessage}',
        );

        if (!_isInitialized && transactions.isNotEmpty) {
          _selectedIndices = Set.from(
            List.generate(transactions.length, (index) => index),
          );
          _isInitialized = true;
        }

        final bool isAllSelected =
            transactions.isNotEmpty &&
                _selectedIndices.length == transactions.length;

        double totalSelectedAmount = 0.0;
        final List<FlatStatementTransaction> selectedTransactions = [];
        for (int i = 0; i < transactions.length; i++) {
          if (_selectedIndices.contains(i)) {
            totalSelectedAmount += transactions[i].dueAmount ?? 0.0;
            selectedTransactions.add(transactions[i]);
          }
        }

        return ListView(
          padding: const EdgeInsets.all(10),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF0F2D52),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  const Text(
                    "SELECTED TOTAL DUE",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "₹${totalSelectedAmount.toStringAsFixed(2)}",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Statement Due: ₹${statement.totalDueAmount.toStringAsFixed(2)} • "
                        "Outstanding: ₹${statement.outstandingBalance.toStringAsFixed(2)}",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _selectedIndices.isEmpty
                        ? null
                        : () {
                      _onProceedPayment(
                        amount: totalSelectedAmount,
                        isPartial: false,
                        transactions: selectedTransactions,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C2CB),
                      disabledBackgroundColor: Colors.grey,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: Text(
                      _selectedIndices.isEmpty
                          ? "SELECT ITEMS TO PAY"
                          : "PAY SELECTED (${_selectedIndices.length}) - ₹${totalSelectedAmount.toStringAsFixed(2)}",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  if (_selectedIndices.isNotEmpty && totalSelectedAmount > 0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () => _showPartialPaymentSheet(
                          context: context,
                          title: 'Pay Partial (${_selectedIndices.length} Selected)',
                          maxAmount: totalSelectedAmount,
                          transactions: selectedTransactions,
                        ),
                        icon: const Icon(Icons.pie_chart_outline, size: 18),
                        label: const Text(
                          "PAY PARTIAL AMOUNT",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFF00C2CB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Invoices (${_selectedIndices.length}/${transactions.length} selected)",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: transactions.isEmpty
                        ? null
                        : () {
                      setState(() {
                        if (isAllSelected) {
                          _selectedIndices.clear();
                        } else {
                          _selectedIndices = Set.from(
                            List.generate(
                              transactions.length,
                                  (index) => index,
                            ),
                          );
                        }
                      });
                    },
                    icon: Icon(
                      isAllSelected ? Icons.deselect : Icons.select_all,
                      size: 18,
                    ),
                    label: Text(isAllSelected ? "Deselect All" : "Select All"),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF0F2D52),
                    ),
                  ),
                ],
              ),
            ),
            ...transactions.asMap().entries.map((entry) {
              final index = entry.key;
              final FlatStatementTransaction transaction = entry.value;
              final bool isSelected = _selectedIndices.contains(index);
              final String statusText = transaction.invoiceStatus ??
                  transaction.paymentStatus ??
                  'PENDING';
              final double dueAmt = transaction.dueAmount ?? 0.0;

              final statusColor = switch (statusText.toUpperCase()) {
                'PAID' => AppColors.success,
                'PENDING' => AppColors.warning,
                'OVERDUE' => AppColors.error,
                'PARTIALLY_PAID' => AppColors.info,
                'CREDITED' => AppColors.success,
                'CANCELLED' => AppColors.error,
                _ => Colors.blueGrey,
              };

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    transaction.invoiceType ??
                        transaction.transactionType ??
                        'Invoice',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice: ${transaction.invoiceNumber ?? 'N/A'}',
                          style: TextStyle(color: statusColor, fontSize: 13),
                        ),
                        Text(
                          'Due: ${_formatDateString(transaction.dueDate)}',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "₹${dueAmt.toStringAsFixed(2)}",
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      Checkbox(
                        value: isSelected,
                        activeColor: const Color(0xFF0F2D52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        onChanged: (bool? value) {
                          setState(() {
                            if (value == true) {
                              _selectedIndices.add(index);
                            } else {
                              _selectedIndices.remove(index);
                            }
                          });
                        },
                      ),
                    ],
                  ),
                  onTap: () => _showInvoiceDetails(context, transaction),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  String _formatDateString(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return 'N/A';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return DateFormat('dd/MM/yyyy').format(parsed);
  }

  void _showPartialPaymentSheet({
    required BuildContext context,
    required String title,
    required double maxAmount,
    required List<FlatStatementTransaction> transactions,
  }) {
    final TextEditingController amountController = TextEditingController(
      text: (maxAmount / 2).toStringAsFixed(2),
    );
    String? errorText;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          void applyPercentage(double fraction) {
            final calculated = maxAmount * fraction;
            amountController.text = calculated.toStringAsFixed(2);
            setSheetState(() => errorText = null);
          }

          void submitPartial() {
            final parsed = double.tryParse(amountController.text.trim());
            if (parsed == null || parsed <= 0) {
              setSheetState(
                    () => errorText = 'Enter a valid amount greater than ₹0',
              );
              return;
            }
            if (parsed > maxAmount) {
              setSheetState(
                    () => errorText =
                'Amount cannot exceed ₹${maxAmount.toStringAsFixed(2)}',
              );
              return;
            }
            Navigator.pop(ctx);
            _onProceedPayment(
              amount: parsed,
              isPartial: parsed < maxAmount,
              transactions: transactions,
            );
          }

          return SafeArea(
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                20 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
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
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Maximum payable: ₹${maxAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Enter Amount (₹)',
                        prefixText: '₹ ',
                        errorText: errorText,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (_) {
                        if (errorText != null) {
                          setSheetState(() => errorText = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final pct in [25, 50, 75]) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => applyPercentage(pct / 100),
                              child: Text('$pct%'),
                            ),
                          ),
                          if (pct != 75) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: submitPartial,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'PROCEED TO PAY',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        amountController.dispose();
      });
    });
  }

  Future<void> _onProceedPayment({
    required double amount,
    required bool isPartial,
    required List<FlatStatementTransaction> transactions,
  }) async {
    if (!mounted) return;

    final result = await context.push<PaymentCheckoutResult>(
      '/payment-checkout',
      extra: PaymentCheckoutArgs(
        payableAmount: amount,
        isPartial: isPartial,
        transactions: transactions,
        onPaymentConfirm: (checkoutResult) {
          debugPrint(
            'Confirmed -> Total: ₹${checkoutResult.finalTotal.toStringAsFixed(2)}, '
                'Method: ${checkoutResult.method.name}, Ref: ${checkoutResult.paymentReference}, '
                'Partial: ${checkoutResult.isPartial}',
          );
        },
      ),
    );

    if (result != null && mounted) {
      debugPrint('Returned from checkout with ref: ${result.paymentReference}');
      _triggerLoadStatement();
    }
  }

  void _showInvoiceDetails(
      BuildContext context,
      FlatStatementTransaction transActions,
      ) {
    final String statusText = transActions.invoiceStatus ??
        transActions.paymentStatus ??
        'PENDING';
    final double dueAmt = transActions.dueAmount ?? 0.0;
    final double paidAmt = transActions.paidAmount ?? 0.0;
    final double creditAdj = transActions.creditAdjustmentAmount ?? 0.0;
    final bool isPaid = statusText.toUpperCase() == 'PAID';

    final statusColor = switch (statusText.toUpperCase()) {
      'PAID' => AppColors.success,
      'PENDING' => AppColors.warning,
      'OVERDUE' => AppColors.error,
      'PARTIALLY_PAID' => AppColors.info,
      'CREDITED' => AppColors.success,
      'CANCELLED' => AppColors.error,
      _ => AppColors.textSecondary,
    };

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
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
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
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        transActions.invoiceType ??
                            transActions.transactionType ??
                            'Invoice',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Invoice ${transActions.invoiceNumber ?? 'N/A'}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL PAYABLE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${dueAmt.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _invoiceDetailRow(
                  Icons.calendar_today_outlined,
                  'Due date',
                  _formatDateString(transActions.dueDate),
                ),
                _invoiceDetailRow(
                  Icons.receipt_long_outlined,
                  'Billing month',
                  transActions.billingMonth ?? 'N/A',
                ),
                _invoiceDetailRow(
                  Icons.home_outlined,
                  'Flat / Building',
                  '${transActions.flatId ?? '-'} / ${transActions.buildingId ?? '-'}',
                ),
                _invoiceDetailRow(
                  Icons.payments_outlined,
                  'Due Amount',
                  '₹${dueAmt.toStringAsFixed(2)}',
                ),
                _invoiceDetailRow(
                  Icons.check_circle_outline,
                  'Paid Amount',
                  '₹${paidAmt.toStringAsFixed(2)}',
                ),
                _invoiceDetailRow(
                  Icons.tune,
                  'Credit Adjustment',
                  '₹${creditAdj.toStringAsFixed(2)}',
                ),
                if (transActions.penaltyReason != null &&
                    transActions.penaltyReason!.trim().isNotEmpty)
                  _invoiceDetailRow(
                    Icons.info_outline,
                    'Penalty Reason',
                    transActions.penaltyReason!,
                  ),
                if ((transActions.description ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Description',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    transActions.description!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (isPaid)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'CLOSE',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      if (dueAmt > 0) ...[
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showPartialPaymentSheet(
                                  context: context,
                                  title:
                                  'Partial Payment - ${transActions.invoiceType ?? 'Invoice'}',
                                  maxAmount: dueAmt,
                                  transactions: [transActions],
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(color: AppColors.primary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'PAY PARTIAL',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _onProceedPayment(
                                amount: dueAmt,
                                isPartial: false,
                                transactions: [transActions],
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'PAY NOW',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _invoiceDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

