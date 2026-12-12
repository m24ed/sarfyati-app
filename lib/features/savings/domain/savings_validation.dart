String savingsEmail(String value) => value.trim().toLowerCase();
bool validSavingsTitle(String value) =>
    value.trim().isNotEmpty && value.length <= 100;
bool validSavingsEmail(String value) =>
    value.length <= 254 &&
    RegExp(r'^[^\s/@]+@[^\s/@]+\.[^\s/@]+$').hasMatch(value);
int savingsMinor(double value) {
  if (!value.isFinite || value < 0 || value > 1000000000000) {
    throw const FormatException('أدخل مبلغًا صالحًا');
  }
  return (value * 100).round();
}
