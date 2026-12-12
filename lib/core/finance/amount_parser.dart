double? parseAmount(String value) {
  final normalized = value
      .replaceAll(',', '')
      .replaceAll('٬', '')
      .replaceAll('د.ع', '')
      .trim();
  return double.tryParse(normalized);
}
