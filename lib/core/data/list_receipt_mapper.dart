import '../models/financial_field_values.dart';
import '../models/list_receipt.dart';
class ListReceiptMapper {
  static ListReceipt fromMap(String id, Map<String, dynamic> data) =>
      ListReceipt(
        id: id,
        createdByUid: data['createdByUid'] as String,
        name: data['name'] as String,
        contentType: data['contentType'] as String,
        size: (data['size'] as num).toInt(),
        createdAt: dateFrom(data['createdAt']),
      );
}
