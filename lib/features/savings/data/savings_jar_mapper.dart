import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/savings_jar_draft.dart';

/// Serializes editable fields, leaving legacy/ownership fields to the repository.
class SavingsJarMapper {
  const SavingsJarMapper._();

  static Map<String, dynamic> toFields(SavingsJarDraft draft) => {
        'title': draft.title,
        'detail': draft.detail,
        'purpose': draft.purpose,
        'targetMinor': draft.targetMinor,
        'targetDate': draft.targetDate == null
            ? null
            : Timestamp.fromDate(draft.targetDate!),
      };
}
