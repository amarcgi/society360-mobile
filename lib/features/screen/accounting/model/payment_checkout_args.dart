import 'package:society360_app/features/screen/accounting/model/flatStatementResponse.dart';
import 'package:society360_app/features/screen/accounting/model/flatStatementTransaction.dart';

import '../payment_checkout_screen.dart';
import 'invoice_Item.dart';


class PaymentCheckoutArgs {
  final double payableAmount;
  final bool isPartial;
  final List<FlatStatementTransaction> transactions;
  final double gatewayFeePercentage;
  final void Function(PaymentCheckoutResult result)? onPaymentConfirm;

  const PaymentCheckoutArgs({
    required this.payableAmount,
    required this.isPartial,
    required this.transactions,
    this.gatewayFeePercentage = 0.0,
    this.onPaymentConfirm,
  });
}