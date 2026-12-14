import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/accounting_repository_impl.dart';
import 'accounting_event.dart';
import 'accounting_state.dart';

class AccountingBloc extends Bloc<AccountingEvent, AccountingState> {
  final AccountingRepository _repository;

  AccountingBloc(this._repository)
      : super( AccountingState()) {
    //on<LoadInvoice>(_onLoadInvoice);
    on<LoadStatement>(_onLoadStatement);
  }

  EventHandler<LoadStatement, AccountingState> get _onLoadStatement => (event, emit) async {
    emit(state.copyWith(status: AccountingStatus.loading));
    try {
      final statement = await _repository.getStatement(flatId: event.flatId, societyId: event.societyId, buildingId: event.buildingId, fromDate: event.fromDate, toDate: event.toDate);
      //debugPrint('Parsed statement: ${statement.length}');
      emit(AccountingState(
        status: AccountingStatus.success,
        statements: statement,
      ));
    } on DioException catch (error) {
      debugPrint('Parsed statement error: ${error.message}');
      final response = error.response?.data;
      final message = response is Map
          ? response['message']?.toString()
          : null;
      emit(AccountingState(
        status: AccountingStatus.failure,
        errorMessage: message ?? error.message ?? 'Failed to load statement',
      ));
    }on FormatException catch (error) {
      debugPrint('Parsed statement format error: ${error.message}');
      emit(AccountingState(
        status: AccountingStatus.failure,
        errorMessage: error.message,
      ));
    }
  };






 /* Future<void> _onLoadInvoice(
      LoadInvoice event,
      Emitter<AccountingState> emit,
      ) async {
    emit(state.copyWith(status: AccountingStatus.loading));

    try {
      final invoices = await _repository.getInvoices(flatId: event.flatId, societyId: event.societyId, buildingId: event.buildingId);
      debugPrint('Parsed invoices: ${invoices.length}');
      emit(AccountingState(
        status: AccountingStatus.success,
        invoices: invoices,
      ));
    } on DioException catch (error) {
      debugPrint('Parsed invoices error: ${error.message}');
      final response = error.response?.data;
      final message = response is Map
          ? response['message']?.toString()
          : null;

      emit(AccountingState(
        status: AccountingStatus.failure,
        errorMessage: message ?? error.message ?? 'Failed to load invoices',
      ));
    } on FormatException catch (error) {
      debugPrint('Parsed invoices format error: ${error.message}');
      emit(AccountingState(
        status: AccountingStatus.failure,
        errorMessage: error.message,
      ));
    }
  }*/
}