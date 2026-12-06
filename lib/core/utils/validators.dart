/// İstemci doğrulamaları — PostgreSQL constraint'leriyle birebir uyumludur.
abstract final class Validators {
  static String? requiredText(
    String? value, {
    required String fieldName,
    int minLength = 2,
    int maxLength = 80,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$fieldName zorunludur.';
    }
    if (trimmed.length < minLength) {
      return '$fieldName en az $minLength karakter olmalıdır.';
    }
    if (trimmed.length > maxLength) {
      return '$fieldName en fazla $maxLength karakter olabilir.';
    }
    return null;
  }

  static String? optionalText(
    String? value, {
    required String fieldName,
    int maxLength = 500,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > maxLength) {
      return '$fieldName en fazla $maxLength karakter olabilir.';
    }
    return null;
  }

  static String? phone(String? value, {bool required = true}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'Telefon numarası zorunludur.' : null;
    }
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15 || trimmed.length > 20) {
      return 'Geçerli bir telefon numarası girin (örn. 0555 123 45 67).';
    }
    return null;
  }

  static String? optionalHttpUrl(String? value, {String fieldName = 'Bağlantı'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return '$fieldName geçerli bir https:// bağlantısı olmalıdır.';
    }
    return null;
  }

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'E-posta adresi zorunludur.';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(trimmed)) {
      return 'Geçerli bir e-posta adresi girin.';
    }
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.length < 6) {
      return 'Şifre en az 6 karakter olmalıdır.';
    }
    return null;
  }
}
