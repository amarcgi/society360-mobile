import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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
import 'model/payment_checkout_args.dart';
import 'payment_checkout_screen.dart';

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
  final Set<String> _selectedKeys = {};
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
      _selectedKeys.clear();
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

  String _txKey(FlatStatementTransaction tx, int index) {
    return '${tx.invoiceId ?? tx.invoiceNumber ?? 'tx'}_$index';
  }

  /// Calculates remaining payable amount for an invoice transaction by subtracting
  /// any CREDIT_ADJUSTMENT or COMPLETED PAYMENT entries linked to its invoiceId.
  double _remainingDueForInvoice(
      FlatStatementTransaction invoiceTx,
      List<FlatStatementTransaction> allTransactions,
      ) {
    final double grossDue = invoiceTx.dueAmount ?? 0.0;
    final int? invId = invoiceTx.invoiceId;
    if (invId == null) return grossDue;

    double settled = 0.0;
    for (final tx in allTransactions) {
      if (tx.transactionType == 'INVOICE') continue;
      final bool matchesInvoice = tx.paidAgainstInvoiceId == invId ||
          tx.creditIssuedAgainstInvoiceId == invId;
      if (!matchesInvoice) continue;

      if (tx.transactionType == 'CREDIT_ADJUSTMENT') {
        settled +=  tx.creditAdjustmentAmount ?? 0.0;
      } else if (tx.transactionType == 'PAYMENT' &&
          (tx.paymentStatus == null ||
              tx.paymentStatus!.toUpperCase() == 'COMPLETED')) {
        settled += tx.paidAmount ?? 0.0;
      }
    }

    final remaining = grossDue - settled;
    return remaining > 0 ? remaining : 0.0;
  }

  List<FlatStatementTransaction> _extractPayableInvoices(
      List<FlatStatementTransaction> allTransactions,
      ) {
    return allTransactions.where((tx) {
      final type = (tx.transactionType ?? '').toUpperCase();
      final status = (tx.invoiceStatus ?? '').toUpperCase();
      if (type != 'INVOICE') return false;
      if (status == 'PAID' || status == 'CANCELLED' || status == 'CREDITED') {
        return false;
      }
      return _remainingDueForInvoice(tx, allTransactions) > 0;
    }).toList();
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
      buildWhen: (previous, current) =>
      previous.status != current.status ||
          previous.statements != current.statements ||
          previous.errorMessage != current.errorMessage,
      builder: (context, state) {
        final FlatStatementResponse statement = state.statements;
        final List<FlatStatementTransaction> allTransactions =
            statement.transactions;
        final List<FlatStatementTransaction> payableInvoices =
        _extractPayableInvoices(allTransactions);

        // Select all payable invoices once on initial load
        if (!_isInitialized && payableInvoices.isNotEmpty) {
          _selectedKeys
            ..clear()
            ..addAll(
              List.generate(
                payableInvoices.length,
                    (i) => _txKey(payableInvoices[i], i),
              ),
            );
          _isInitialized = true;
        }

        final bool isAllSelected = payableInvoices.isNotEmpty &&
            _selectedKeys.length == payableInvoices.length;

        double totalSelectedAmount = 0.0;
        final List<FlatStatementTransaction> selectedTransactions = [];
        for (int i = 0; i < payableInvoices.length; i++) {
          final tx = payableInvoices[i];
          if (_selectedKeys.contains(_txKey(tx, i))) {
            totalSelectedAmount += _remainingDueForInvoice(tx, allTransactions);
            selectedTransactions.add(tx);
          }
        }

        return RefreshIndicator(
          onRefresh: () async => _triggerLoadStatement(),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // Summary Card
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
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Statement Due: '),
                          TextSpan(
                            text: '₹${statement.totalDueAmount.toStringAsFixed(2)}',
                            style: const TextStyle(color: Colors.amberAccent),
                          ),
                          const TextSpan(text: ' • Outstanding: '),
                          TextSpan(
                            text: '₹${statement.outstandingBalance.toStringAsFixed(2)}',
                            style: const TextStyle(color: AppColors.accentRed),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: selectedTransactions.isEmpty ||
                          totalSelectedAmount <= 0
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
                        selectedTransactions.isEmpty
                            ? "SELECT ITEMS TO PAY"
                            : "PAY SELECTED (${selectedTransactions.length}) - ₹${totalSelectedAmount.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    if (selectedTransactions.isNotEmpty &&
                        totalSelectedAmount > 0) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _showPartialPaymentSheet(
                            context: context,
                            title:
                            'Pay Partial (${selectedTransactions.length} Selected)',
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

              const SizedBox(height: 8),

              // Select All / Deselect All Header Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Invoices (${selectedTransactions.length}/${payableInvoices.length} selected)",
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: payableInvoices.isEmpty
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
                                  payableInvoices.length,
                                      (i) => _txKey(payableInvoices[i], i),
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

              if (payableInvoices.isEmpty &&
                  state.status == AccountingStatus.success)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No pending dues found.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),

              // Payable Invoice Cards
              ...payableInvoices.asMap().entries.map((entry) {
                final int index = entry.key;
                final FlatStatementTransaction tx = entry.value;
                final String key = _txKey(tx, index);
                final bool isSelected = _selectedKeys.contains(key);
                final double payableAmt =
                _remainingDueForInvoice(tx, allTransactions);
                final String statusText = tx.invoiceStatus ?? 'PENDING';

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
                      tx.invoiceType ?? 'Invoice',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Invoice: ${tx.invoiceNumber ?? 'N/A'}',
                            style: TextStyle(color: statusColor, fontSize: 13),
                          ),
                          Text(
                            'Due: ${_formatDateString(tx.dueDate)}',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 13,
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
                              "₹${payableAmt.toStringAsFixed(2)}",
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
                        const SizedBox(width: 6),
                        Checkbox(
                          value: isSelected,
                          activeColor: const Color(0xFF0F2D52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (bool? value) {
                            setState(() {
                              if (value == true) {
                                _selectedKeys.add(key);
                              } else {
                                _selectedKeys.remove(key);
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    onTap: () => _showInvoiceDetails(
                      context,
                      tx,
                      payableAmt,
                       statement
                    ),
                  ),
                );
              }),
            ],
          ),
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PartialPaymentSheet(
        title: title,
        maxAmount: maxAmount,
        onProceed: (parsedAmount, isPartial) {
          _onProceedPayment(
            amount: parsedAmount,
            isPartial: isPartial,
            transactions: transactions,
          );
        },
      ),
    );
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
      FlatStatementTransaction transaction,
      double remainingPayable,
      FlatStatementResponse statement
      ) {
    final String statusText = transaction.invoiceStatus ?? 'PENDING';
    final double grossDue = transaction.dueAmount ?? 0.0;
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
                        transaction.invoiceType ?? 'Invoice',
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
                  'Invoice ${transaction.invoiceNumber ?? 'N/A'}',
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
                        'REMAINING PAYABLE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${remainingPayable.toStringAsFixed(2)}',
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
                  _formatDateString(transaction.dueDate),
                ),
                _invoiceDetailRow(
                  Icons.receipt_long_outlined,
                  'Billing month',
                  transaction.billingMonth ?? 'N/A',
                ),
                _invoiceDetailRow(
                  Icons.home_outlined,
                  'Flat / Building',
                  '${statement.flatId ?? '-'} / ${statement.buildingId ?? '-'}',
                ),
                _invoiceDetailRow(
                  Icons.payments_outlined,
                  'Original Invoice Amount',
                  '₹${grossDue.toStringAsFixed(2)}',
                ),
                _invoiceDetailRow(
                  Icons.account_balance_wallet_outlined,
                  'Remaining Payable',
                  '₹${remainingPayable.toStringAsFixed(2)}',
                ),
                if (transaction.penaltyReason != null &&
                    transaction.penaltyReason!.trim().isNotEmpty)
                  _invoiceDetailRow(
                    Icons.info_outline,
                    'Penalty Reason',
                    transaction.penaltyReason!,
                  ),
                if ((transaction.description ?? '').trim().isNotEmpty) ...[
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
                    transaction.description!,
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
                      if (remainingPayable > 0) ...[
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showPartialPaymentSheet(
                                  context: context,
                                  title:
                                  'Partial Payment - ${transaction.invoiceType ?? 'Invoice'}',
                                  maxAmount: remainingPayable,
                                  transactions: [transaction],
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
                                amount: remainingPayable,
                                isPartial: false,
                                transactions: [transaction],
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

class _PartialPaymentSheet extends StatefulWidget {
  final String title;
  final double maxAmount;
  final void Function(double amount, bool isPartial) onProceed;

  const _PartialPaymentSheet({
    required this.title,
    required this.maxAmount,
    required this.onProceed,
  });

  @override
  State<_PartialPaymentSheet> createState() => _PartialPaymentSheetState();
}

class _PartialPaymentSheetState extends State<_PartialPaymentSheet> {
  late final TextEditingController _amountController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: (widget.maxAmount / 2).toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _applyPercentage(double fraction) {
    final calculated = widget.maxAmount * fraction;
    _amountController.text = calculated.toStringAsFixed(2);
    setState(() => _errorText = null);
  }

  void _submitPartial() {
    final parsed = double.tryParse(_amountController.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = 'Enter a valid amount greater than ₹0');
      return;
    }
    if (parsed > widget.maxAmount) {
      setState(
            () => _errorText =
        'Amount cannot exceed ₹${widget.maxAmount.toStringAsFixed(2)}',
      );
      return;
    }
    Navigator.pop(context);
    widget.onProceed(parsed, parsed < widget.maxAmount);
  }

  @override
  Widget build(BuildContext context) {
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
          20 + MediaQuery.of(context).viewInsets.bottom,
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
                widget.title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Maximum payable: ₹${widget.maxAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Enter Amount (₹)',
                  prefixText: '₹ ',
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final pct in [25, 50, 75]) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _applyPercentage(pct / 100),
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
                  onPressed: _submitPartial,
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
  }
}