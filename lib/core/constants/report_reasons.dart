/// İlan şikayet nedenleri (veritabanındaki `reports.reason` ile birebir).
enum ReportReason {
  yaniltici('yaniltici', 'Yanıltıcı veya yanlış bilgi'),
  uygunsuz('uygunsuz', 'Uygunsuz içerik'),
  dolandiricilik('dolandiricilik', 'Dolandırıcılık şüphesi'),
  ayrimcilik('ayrimcilik', 'Ayrımcı veya kural dışı ilan'),
  diger('diger', 'Diğer');

  const ReportReason(this.value, this.label);

  final String value;
  final String label;

  static ReportReason fromValue(String? value) {
    return ReportReason.values.firstWhere(
      (r) => r.value == value,
      orElse: () => ReportReason.diger,
    );
  }
}
