
class FlatStatementTransaction {
  final String? transactionType;
  final String? invoiceType;
  final String? invoiceStatus;
  final String? invoiceNumber;
  final String? description;
  final String? accountingEntryType;
  final DateTime? transactionDate;
  final double? dueAmount;
  final String? billingMonth;
  final String? createdAt;
  final String? dueDate;
  final double? paidAmount;
  final DateTime? paidAt;
  final String? issuedBy;
  final String? creditIssueReason;
  final int? creditIssuedAgainInstInvoiceId;

  final String? societyId;
  final int? buildingId;
  final int? flatId;
  final String? updatedAt;
  final int? createdBy;
  final int? updatedBy;
  final bool isActive;

  final int? paymentId;
  final String? paidBy;
  final int? paidAgainstInvoiceId;
  final String? paymentMethod;
  final String? transactionReference;
  final String? notes;
  final String? paymentStatus;

  final int? creditAdjustmentId;
  final double? creditAdjustmentAmount;
  final String? creditAdjustmentReason;

  final int? invoiceId;
  final String? invoiceGeneratedBy;
  final DateTime? invoiceGeneratedAt;
  final String? penaltyReason;
  final String? penaltyAgainstOriginalInvoiceNumber;

  const FlatStatementTransaction({
    this.transactionType,
    this.invoiceType,
    this.invoiceStatus,
    this.invoiceNumber,
    this.description,
    this.accountingEntryType,
    this.transactionDate,
    this.dueAmount,
    this.billingMonth,
    this.createdAt,
    this.dueDate,
    this.paidAmount,
    this.paidAt,
    this.issuedBy,
    this.creditIssueReason,
    this.creditIssuedAgainInstInvoiceId,
    this.societyId,
    this.buildingId,
    this.flatId,
    this.updatedAt,
    this.createdBy,
    this.updatedBy,
    this.isActive = false,
    this.paymentId,
    this.paidBy,
    this.paidAgainstInvoiceId,
    this.paymentMethod,
    this.transactionReference,
    this.notes,
    this.paymentStatus,
    this.creditAdjustmentId,
    this.creditAdjustmentAmount,
    this.creditAdjustmentReason,
    this.invoiceId,
    this.invoiceGeneratedBy,
    this.invoiceGeneratedAt,
    this.penaltyReason,
    this.penaltyAgainstOriginalInvoiceNumber,
  });

  factory FlatStatementTransaction.fromJson(Map<String, dynamic> json) {
    String? readString(String key) => json[key]?.toString();

    int? readInt(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is int) return value;
      if (value is num && value == value.toInt()) return value.toInt();

      final parsed = int.tryParse(value.toString());
      if (parsed == null) {
        throw FormatException('Invalid integer for "$key": $value');
      }
      return parsed;
    }

    double? readDouble(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is num) return value.toDouble();

      final parsed = double.tryParse(value.toString());
      if (parsed == null) {
        throw FormatException('Invalid number for "$key": $value');
      }
      return parsed;
    }

    DateTime? readDateTime(String key) {
      final value = json[key];
      if (value == null) return null;

      final parsed = DateTime.tryParse(value.toString());
      if (parsed == null) {
        throw FormatException('Invalid date-time for "$key": $value');
      }
      return parsed;
    }

    bool readBool(String key) {
      final value = json[key];
      if (value == null) return false;
      if (value is bool) return value;
      if (value == 'true') return true;
      if (value == 'false') return false;

      throw FormatException('Invalid boolean for "$key": $value');
    }

    return FlatStatementTransaction(
      transactionType: readString('transactionType'),
      invoiceType: readString('invoiceType'),
      invoiceStatus: readString('invoiceStatus'),
      invoiceNumber: readString('invoiceNumber'),
      description: readString('description'),
      accountingEntryType: readString('accountingEntryType'),
      transactionDate: readDateTime('transactionDate'),
      dueAmount: readDouble('dueAmount'),
      billingMonth: readString('billingMonth'),
      createdAt: readString('createdAt'),
      dueDate: readString('dueDate'),
      paidAmount: readDouble('paidAmount'),
      paidAt: readDateTime('paidAt'),
      issuedBy: readString('issuedBy'),
      creditIssueReason: readString('creditIssueReason'),
      creditIssuedAgainInstInvoiceId:
      readInt('creditIssuedAgainInstInvoiceId'),
      societyId: readString('societyId'),
      buildingId: readInt('buildingId'),
      flatId: readInt('flatId'),
      updatedAt: readString('updatedAt'),
      createdBy: readInt('createdBy'),
      updatedBy: readInt('updatedBy'),
      isActive:  readBool('active') || readBool('isActive'),
      paymentId: readInt('paymentId'),
      paidBy: readString('paidBy'),
      paidAgainstInvoiceId: readInt('paidAgainstInvoiceId'),
      paymentMethod: readString('paymentMethod'),
      transactionReference: readString('transactionReference'),
      notes: readString('notes'),
      paymentStatus: readString('paymentStatus'),
      creditAdjustmentId: readInt('creditAdjustmentId'),
      creditAdjustmentAmount: readDouble('creditAdjustmentAmount'),
      creditAdjustmentReason: readString('creditAdjustmentReason'),
      invoiceId: readInt('invoiceId'),
      invoiceGeneratedBy: readString('invoiceGeneratedBy'),
      invoiceGeneratedAt: readDateTime('invoiceGeneratedAt'),
      penaltyReason: readString('penaltyReason'),
      penaltyAgainstOriginalInvoiceNumber:
      readString('penaltyAgainstOriginalInvoiceNumber'),
    );
  }

  Map<String, dynamic> toJson() => {
    'transactionType': transactionType,
    'invoiceType': invoiceType,
    'invoiceStatus': invoiceStatus,
    'invoiceNumber': invoiceNumber,
    'description': description,
    'accountingEntryType': accountingEntryType,
    'transactionDate': transactionDate?.toIso8601String(),
    'dueAmount': dueAmount,
    'billingMonth': billingMonth,
    'createdAt': createdAt,
    'dueDate': dueDate,
    'paidAmount': paidAmount,
    'paidAt': paidAt?.toIso8601String(),
    'issuedBy': issuedBy,
    'creditIssueReason': creditIssueReason,
    'creditIssuedAgainInstInvoiceId': creditIssuedAgainInstInvoiceId,
    'societyId': societyId,
    'buildingId': buildingId,
    'flatId': flatId,
    'updatedAt': updatedAt,
    'createdBy': createdBy,
    'updatedBy': updatedBy,
    'isActive': isActive,
    'paymentId': paymentId,
    'paidBy': paidBy,
    'paidAgainstInvoiceId': paidAgainstInvoiceId,
    'paymentMethod': paymentMethod,
    'transactionReference': transactionReference,
    'notes': notes,
    'paymentStatus': paymentStatus,
    'creditAdjustmentId': creditAdjustmentId,
    'creditAdjustmentAmount': creditAdjustmentAmount,
    'creditAdjustmentReason': creditAdjustmentReason,
    'invoiceId': invoiceId,
    'invoiceGeneratedBy': invoiceGeneratedBy,
    'invoiceGeneratedAt': invoiceGeneratedAt?.toIso8601String(),
    'penaltyReason': penaltyReason,
    'penaltyAgainstOriginalInvoiceNumber':
    penaltyAgainstOriginalInvoiceNumber,
  };
}