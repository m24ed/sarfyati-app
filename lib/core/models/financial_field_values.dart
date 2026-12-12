import 'package:cloud_firestore/cloud_firestore.dart';

DateTime dateFrom(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

double numberFrom(dynamic value) => value is num ? value.toDouble() : 0;

