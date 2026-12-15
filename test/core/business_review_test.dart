import 'package:flutter_test/flutter_test.dart';
import 'package:locale/features/business/data/business_review_repository.dart';
import 'package:locale/features/business/domain/business_review.dart';

void main() {
  test('QR URL üretimi ve çözümlemesi birebir eşleşir', () {
    const bizId = '11111111-1111-4111-8111-111111111101';
    const token = 'a1b2c3d4e5f6a1b2c3d4e5f6';

    final url = BusinessReviewRepository.buildQrCheckinUrl(
      businessId: bizId,
      qrToken: token,
    );
    expect(
      url,
      'https://jenjenrosso.github.io/locale/#/business/$bizId?checkin=$token',
    );

    final parsed = BusinessReviewRepository.parseQrPayload(url);
    expect(parsed, isNotNull);
    expect(parsed!.businessId, bizId);
    expect(parsed.qrToken, token);
  });

  test('Özel locale:// şeması ve doğrudan path URL de çözümlenir', () {
    final p1 = BusinessReviewRepository.parseQrPayload(
      'locale://checkin/biz-123/tok-999',
    );
    expect(p1, isNotNull);
    expect(p1!.businessId, 'biz-123');
    expect(p1.qrToken, 'tok-999');

    final p2 = BusinessReviewRepository.parseQrPayload(
      'https://jenjenrosso.github.io/locale/business/biz-456?checkin=tok-888',
    );
    expect(p2, isNotNull);
    expect(p2!.businessId, 'biz-456');
    expect(p2.qrToken, 'tok-888');

    expect(
      BusinessReviewRepository.parseQrPayload('https://example.com/rastgele'),
      isNull,
    );
  });

  test('BusinessRatingSummary 3 oy eşiği ve en popüler etiket sıralaması', () {
    const lowCount = BusinessRatingSummary(
      reviewCount: 2,
      averageRating: 5.0,
      tagCounts: {ReviewTag.lezzetli: 2},
    );
    expect(lowCount.isPubliclyVisible, isFalse);

    const visible = BusinessRatingSummary(
      reviewCount: 6,
      averageRating: 4.5,
      tagCounts: {
        ReviewTag.temiz: 2,
        ReviewTag.gulerYuzlu: 5,
        ReviewTag.lezzetli: 4,
      },
      myRating: 5,
      myTags: [ReviewTag.gulerYuzlu],
    );
    expect(visible.isPubliclyVisible, isTrue);
    expect(visible.hasMyReview, isTrue);
    expect(visible.topTags.first.key, ReviewTag.gulerYuzlu);
    expect(visible.topTags.first.value, 5);
  });
}
