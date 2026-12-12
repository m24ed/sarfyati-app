import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/savings_models.dart';

SharedSavings savingsJarFromFields(String id, Map<String, dynamic> d) =>
    SharedSavings(
        id: id,
        title: d['title'] as String,
        ownerUid: d['ownerUid'] as String,
        ownerName: d['ownerName'] as String,
        ownerEmail: d['ownerEmail'] as String,
        purpose: d['purpose'] as String,
        detail: d['detail'] as String,
        targetMinor: (d['targetMinor'] as num).toInt(),
        archived: d['archived'] == true,
        emails: List<String>.from(d['memberEmails'] as List),
        virtualMembers: Map<String, String>.from(d['virtualMembers'] as Map),
        targetDate: (d['targetDate'] as Timestamp?)?.toDate());
SavingsContribution savingsContributionFromFields(
    String id, Map<String, dynamic> d) {
  final date = (d['date'] as Timestamp).toDate();
  return SavingsContribution(
      id: id,
      amountMinor: (d['amountMinor'] as num).toInt(),
      fundingOwnerUid: d['fundingOwnerUid'] as String?,
      walletTransactionId: d['walletTransactionId'] as String?,
      participant: d['participantKey'] as String,
      participantName: d['participantName'] as String? ?? '',
      actorUid: d['actorUid'] as String? ?? '',
      actorName: d['actorName'] as String? ?? '',
      note: d['note'] as String? ?? '',
      date: date,
      recordedAt: (d['createdAt'] as Timestamp?)?.toDate() ?? date);
}

void validateSharedSavings(Map<String, dynamic> data) {
  final jar = savingsJarFromFields('', data);
  if (!validSavingsTitle(jar.title) ||
      jar.detail.length > 2000 ||
      !savingsPurposes.containsKey(jar.purpose) ||
      jar.targetMinor < 0 ||
      jar.targetMinor > 100000000000000) {
    throw const FormatException('تحقق من اسم الحصالة والمبلغ المستهدف');
  }
  if (jar.emails.length > 30 ||
      jar.emails.toSet().length != jar.emails.length ||
      jar.emails.any((e) =>
          !validSavingsEmail(e) ||
          e != savingsEmail(e) ||
          e == jar.ownerEmail)) {
    throw const FormatException(
        'البريد غير صالح أو مكرر؛ الحد الأقصى 30 مشاركًا بالبريد');
  }
  if (jar.virtualMembers.length > 30 ||
      jar.virtualMembers.values.any((v) => v.trim().isEmpty || v.length > 80)) {
    throw const FormatException(
        'أدخل اسمًا حتى 80 حرفًا؛ الحد الأقصى 30 مشاركًا افتراضيًا');
  }
}
