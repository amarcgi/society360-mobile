import 'package:equatable/equatable.dart';

abstract class AccountingEvent extends Equatable {
  const AccountingEvent();

  @override
  List<Object?> get props => [];
}

class LoadInvoice extends AccountingEvent {
  final String flatId;
  final String societyId;
  final String buildingId;
  final String mobileNo;


  const LoadInvoice({required this.flatId,required this.societyId,required this.buildingId,required this.mobileNo});

  @override
  List<Object?> get props => [flatId, societyId, buildingId, mobileNo];
}




class LoadStatement extends AccountingEvent {
  final String flatId;
  final String societyId;
  final String buildingId;
  final String? fromDate;
  final String? toDate;


  const LoadStatement({required this.flatId, required this.societyId, required this.buildingId,  this.fromDate, this.toDate});

  @override
  List<Object?> get props => [flatId, societyId, buildingId, fromDate, toDate];
}