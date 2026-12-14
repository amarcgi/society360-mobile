import 'dart:convert';
import 'flatStatementTransaction.dart';

class FlatStatementResponse {
  final int buildingId;
  final int flatId;
  final DateTime generatedAt;
  final double outstandingBalance;
  final String societyId;
  final double totalCreditAdjustments;
  final double totalCredits;
  final double totalDueAmount;
  final double totalPaymentsByFlat;
  final List<FlatStatementTransaction> transactions;

  const FlatStatementResponse.empty()
      : buildingId = 0,
        flatId = 0,
        generatedAt = const _EpochDateTime(),
        outstandingBalance = 0,
        societyId = '',
        totalCreditAdjustments = 0,
        totalCredits = 0,
        totalDueAmount = 0,
        totalPaymentsByFlat = 0,
        transactions = const [];

  const FlatStatementResponse({
    required this.buildingId,
    required this.flatId,
    required this.generatedAt,
    required this.outstandingBalance,
    required this.societyId,
    required this.totalCreditAdjustments,
    required this.totalCredits,
    required this.totalDueAmount,
    required this.totalPaymentsByFlat,
    required this.transactions,
  });

  factory FlatStatementResponse.fromJson(Map<String, dynamic> json) {
    int readInt(String key, {int fallback = 0}) {
      final value = json[key];
      if (value == null) return fallback;
      if (value is int) return value;
      if (value is num) return value.toInt();

      final parsed = int.tryParse(value.toString().trim());
      return parsed ?? fallback;
    }

    double readDouble(String key, {double fallback = 0.0}) {
      final value = json[key];
      if (value == null) return fallback;
      if (value is num) return value.toDouble();

      final parsed = double.tryParse(value.toString().trim());
      return parsed ?? fallback;
    }

    DateTime readDateTime(String key) {
      final value = json[key];
      if (value == null) return DateTime.now();
      if (value is DateTime) return value;
      return DateTime.tryParse(value.toString()) ?? DateTime.now();
    }

    final rawTransactions = json['transactions'];
    final List<FlatStatementTransaction> transactions = [];
    if (rawTransactions is List) {
      for (final item in rawTransactions) {
        if (item is Map) {
          transactions.add(
            FlatStatementTransaction.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final societyId = json['societyId']?.toString() ?? '';

    return FlatStatementResponse(
      buildingId: readInt('buildingId'),
      flatId: readInt('flatId'),
      generatedAt: readDateTime('generatedAt'),
      outstandingBalance: readDouble('outstandingBalance'),
      societyId: societyId,
      totalCreditAdjustments: readDouble('totalCreditAdjustments'),
      totalCredits: readDouble('totalCredits'),
      totalDueAmount: readDouble('totalDueAmount'),
      totalPaymentsByFlat: readDouble('totalPaymentsByFlat'),
      transactions: transactions,
    );
  }

  static FlatStatementResponse fromJsonList(dynamic json) {
    dynamic payload = json;

    if (payload is String) {
      final trimmed = payload.trim();
      if (trimmed.isEmpty) {
        return const FlatStatementResponse.empty();
      }
      payload = jsonDecode(trimmed);
    }

    if (payload == null) {
      return const FlatStatementResponse.empty();
    }

    if (payload is Map && !payload.containsKey('transactions')) {
      payload = payload['data'] ??
          payload['result'] ??
          payload['statement'] ??
          payload;
    }

    if (payload is Map) {
      return FlatStatementResponse.fromJson(Map<String, dynamic>.from(payload));
    }

    if (payload is List) {
      if (payload.isEmpty) {
        return const FlatStatementResponse.empty();
      }
      final firstMap = payload.firstWhere(
            (item) => item is Map,
        orElse: () => null,
      );
      if (firstMap is Map) {
        return FlatStatementResponse.fromJson(
          Map<String, dynamic>.from(firstMap),
        );
      }
      throw FormatException(
        'Invalid flat statement item type: ${payload.first.runtimeType}',
      );
    }

    throw FormatException(
      'Expected a list or map for flat statement, got ${payload.runtimeType}',
    );
  }

  Map<String, dynamic> toJson() => {
    'buildingId': buildingId,
    'flatId': flatId,
    'generatedAt': generatedAt.toIso8601String(),
    'outstandingBalance': outstandingBalance,
    'societyId': societyId,
    'totalCreditAdjustments': totalCreditAdjustments,
    'totalCredits': totalCredits,
    'totalDueAmount': totalDueAmount,
    'totalPaymentsByFlat': totalPaymentsByFlat,
    'transactions': transactions.map((item) => item.toJson()).toList(),
  };
}

class _EpochDateTime implements DateTime {
  const _EpochDateTime();

  DateTime get _dt => DateTime.fromMillisecondsSinceEpoch(0);

  @override
  dynamic noSuchMethod(Invocation invocation) => _dt;
}