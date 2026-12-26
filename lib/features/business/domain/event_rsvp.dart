/// Etkinlik "Katılıyorum" (RSVP) özeti.
class EventRsvpSummary {
  const EventRsvpSummary({
    required this.count,
    required this.isGoing,
  });

  const EventRsvpSummary.empty()
      : count = 0,
        isGoing = false;

  final int count;
  final bool isGoing;

  factory EventRsvpSummary.fromJson(Map<String, dynamic> json) {
    return EventRsvpSummary(
      count: (json['count'] as num?)?.toInt() ?? 0,
      isGoing: json['going'] == true,
    );
  }
}

/// Topluluk yöneticisinin gördüğü etkinlik katılımcı kaydı.
class EventAttendee {
  const EventAttendee({
    required this.userId,
    required this.fullName,
    this.email,
    required this.rsvpAt,
  });

  final String userId;
  final String fullName;
  final String? email;
  final DateTime rsvpAt;

  factory EventAttendee.fromJson(Map<String, dynamic> json) {
    final rawName = (json['full_name'] as String?)?.trim();
    return EventAttendee(
      userId: json['user_id'] as String,
      fullName: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : 'Locale Üyesi',
      email: json['email'] as String?,
      rsvpAt: DateTime.parse(json['rsvp_at'] as String),
    );
  }
}

/// Sadece onaylı topluluk üyelerine açık sohbet grubu davet bağlantısı.
class CommunityChatLink {
  const CommunityChatLink({
    required this.hasLink,
    this.url,
    this.label,
  });

  const CommunityChatLink.none()
      : hasLink = false,
        url = null,
        label = null;

  final bool hasLink;
  final String? url;
  final String? label;

  bool get isUnlocked => hasLink && url != null && url!.trim().isNotEmpty;

  String get platformName {
    final raw = url?.toLowerCase() ?? '';
    if (raw.contains('chat.whatsapp.com')) return 'WhatsApp';
    if (raw.contains('t.me') || raw.contains('telegram.me')) return 'Telegram';
    if (raw.contains('discord.gg') || raw.contains('discord.com/invite')) {
      return 'Discord';
    }
    return 'Sohbet Grubu';
  }

  static final RegExp _allowedInviteRe = RegExp(
    r'^https://(chat\.whatsapp\.com|t\.me|telegram\.me|discord\.gg|discord\.com/invite)/[A-Za-z0-9_/\-+?=&.%]+$',
    caseSensitive: false,
  );

  /// İsteğe bağlı sohbet grubu davet linkini doğrular; boşsa geçerlidir (linki temizlemek için).
  static String? validateInviteUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (!_allowedInviteRe.hasMatch(trimmed)) {
      return 'Yalnızca https://chat.whatsapp.com/, https://t.me/ veya https://discord.gg/ linki girilebilir.';
    }
    return null;
  }

  factory CommunityChatLink.fromJson(Map<String, dynamic> json) {
    return CommunityChatLink(
      hasLink: json['has_link'] == true,
      url: (json['url'] as String?)?.trim(),
      label: (json['label'] as String?)?.trim(),
    );
  }
}
