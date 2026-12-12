import 'savings_validation.dart';
import '../../../core/finance/amount_parser.dart';

/// Validated form input. Persistence and wallet funding are handled elsewhere.
class SavingsContributionInput {
  const SavingsContributionInput._(
      this.participantKey, this.amountMinor, this.date, this.note);

  final String participantKey;
  final int amountMinor;
  final DateTime date;
  final String note;

  factory SavingsContributionInput.fromForm({
    required String participantKey,
    required String amountText,
    required DateTime date,
    required String note,
  }) {
    final value = parseAmount(amountText);
    if (value == null || savingsMinor(value) <= 0) {
      throw const FormatException('أدخل مبلغًا أكبر من صفر');
    }
    return SavingsContributionInput._(
        participantKey, savingsMinor(value), date, note.trim());
  }
}

class SavingsMemberInput {
  const SavingsMemberInput._(this.value, this.isVirtual);

  final String value;
  final bool isVirtual;

  factory SavingsMemberInput.fromForm(String text, {required bool isVirtual}) {
    final value = text.trim();
    if (isVirtual
        ? value.isEmpty || value.length > 80
        : !validSavingsEmail(savingsEmail(value))) {
      throw FormatException(
          isVirtual ? 'أدخل اسم المشارك' : 'أدخل بريدًا صالحًا');
    }
    return SavingsMemberInput._(value, isVirtual);
  }
}
