import 'package:equatable/equatable.dart';

import '../model/flatStatementResponse.dart';
import '../model/invoice_Item.dart';

enum AccountingStatus { initial, loading, success, failure }

class AccountingState extends Equatable {
  final AccountingStatus status;
  //final List<InvoiceItem> invoices;
   FlatStatementResponse statements;
  final String? errorMessage;

  AccountingState({
    this.status = AccountingStatus.initial,
    FlatStatementResponse? statements,
    this.errorMessage,
  }) : statements = statements ?? FlatStatementResponse.empty();



  AccountingState copyWith({
    AccountingStatus? status,
    //List<InvoiceItem>? invoices,
    FlatStatementResponse? statement,
    String? errorMessage,
  }) {
    return AccountingState(
      status: status ?? this.status,
      //invoices: invoices ?? this.invoices,
      statements: statements ?? this.statements,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status,  statements, errorMessage];
}