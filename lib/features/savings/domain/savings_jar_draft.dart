import '../../../core/finance/amount_parser.dart';
import 'savings_validation.dart';

/// Editable jar fields only; ownership and storage metadata belong to data.
class SavingsJarDraft {
  const SavingsJarDraft._({
    required this.title,
    required this.detail,
    required this.purpose,
    required this.targetMinor,
    required this.targetDate,
  });

  final String title;
  final String detail;
  final String purpose;
  final int targetMinor;
  final DateTime? targetDate;

  /// Preserves the form's existing normalization and validation order.
  /// Full document validation remains in the repository after metadata merges.
  factory SavingsJarDraft.fromForm({
    required String title,
    required String detail,
    required String purpose,
    required String targetText,
    required DateTime? targetDate,
  }) {
    final normalizedTitle = title.trim();
    if (!validSavingsTitle(normalizedTitle)) {
      throw const FormatException('أدخل اسمًا للحصالة حتى 100 حرف');
    }
    final amount = targetText.isEmpty ? 0.0 : parseAmount(targetText);
    if (amount == null) throw const FormatException('المبلغ غير صالح');
    return SavingsJarDraft._(
      title: normalizedTitle,
      detail: detail.trim(),
      purpose: purpose,
      targetMinor: savingsMinor(amount),
      targetDate: targetDate,
    );
  }
}
