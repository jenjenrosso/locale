import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../core/constants/business_categories.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../core/widgets/post_badges.dart';
import '../../domain/feed_post.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onTap,
    this.isSaved = false,
    this.onToggleSave,
    this.showBusinessRow = true,
    this.travelEstimate,
  });

  final FeedPost post;
  final VoidCallback onTap;
  final bool isSaved;
  final VoidCallback? onToggleSave;
  final bool showBusinessRow;
  final TravelEstimate? travelEstimate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);
    final remaining = DateFormatters.formatRemaining(post.expiresAt);
    final isUrgent =
        post.expiresAt.toUtc().difference(DateTime.now().toUtc()).inHours < 48;
    final hasImage = post.imageUrl != null && post.imageUrl!.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: CachedNetworkImage(
                  imageUrl: post.imageUrl!,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => _EditorialCoverBanner(
                    post: post,
                    accent: accent,
                    compact: false,
                  ),
                  errorWidget: (_, _, _) => _EditorialCoverBanner(
                    post: post,
                    accent: accent,
                    compact: false,
                  ),
                ),
              )
            else
              _EditorialCoverBanner(
                post: post,
                accent: accent,
                compact: true,
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _buildTypeBadges(accent),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: remaining,
                        backgroundColor: isUrgent
                            ? const Color(0xFFFFF1E6)
                            : theme.colorScheme.surfaceContainerHighest,
                        foregroundColor: isUrgent
                            ? const Color(0xFFB54708)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      letterSpacing: -0.15,
                    ),
                  ),
                  if (_subtitleLine() != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _subtitleLine()!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (travelEstimate != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(
                          label: travelEstimate!.distanceLabel,
                          icon: Icons.near_me_outlined,
                          backgroundColor: const Color(0xFFE8F1FB),
                          foregroundColor: const Color(0xFF1D5D9B),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.directions_walk_rounded,
                              size: 14,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              travelEstimate!.walkingLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.directions_car_outlined,
                              size: 14,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              travelEstimate!.drivingLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                  if (showBusinessRow) ...[
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        BusinessAvatar(
                          name: post.businessName,
                          logoUrl: post.businessLogoUrl,
                          radius: 16,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post.businessName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${post.district} • ${post.categoryEnum.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onToggleSave != null)
                          IconButton(
                            onPressed: onToggleSave,
                            tooltip: isSaved ? 'Kaydı kaldır' : 'Kaydet',
                            icon: Icon(
                              isSaved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              color: isSaved
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildTypeBadges(Color accent) {
    final badges = <Widget>[];
    switch (post.postType) {
      case PostType.campaign:
        badges.add(
          StatusPill(
            label: post.discountBadge ?? 'Kampanya',
            icon: Icons.local_offer_rounded,
            backgroundColor: accent.withValues(alpha: 0.12),
            foregroundColor: accent,
          ),
        );
        if (post.priceText != null) {
          badges.add(
            StatusPill(
              label: post.priceText!,
              backgroundColor: post.isFreeEvent
                  ? const Color(0xFFE7F6EC)
                  : const Color(0xFFF2F4F7),
              foregroundColor: post.isFreeEvent
                  ? const Color(0xFF0F7A43)
                  : const Color(0xFF344054),
            ),
          );
        }
      case PostType.event:
        if (post.eventStartAt != null) {
          badges.add(
            StatusPill(
              label: DateFormatters.formatEventShort(post.eventStartAt!),
              icon: Icons.calendar_today_rounded,
              backgroundColor: accent.withValues(alpha: 0.12),
              foregroundColor: accent,
            ),
          );
        }
        if (post.priceText != null) {
          badges.add(
            StatusPill(
              label: post.priceText!,
              backgroundColor: post.isFreeEvent
                  ? const Color(0xFFE7F6EC)
                  : const Color(0xFFF2F4F7),
              foregroundColor: post.isFreeEvent
                  ? const Color(0xFF0F7A43)
                  : const Color(0xFF344054),
            ),
          );
        }
      case PostType.announcement:
        badges.add(
          StatusPill(
            label: 'Duyuru',
            icon: Icons.campaign_rounded,
            backgroundColor: accent.withValues(alpha: 0.12),
            foregroundColor: accent,
          ),
        );
        if (post.isMembersOnly) {
          badges.add(
            const StatusPill(
              label: 'Sadece Üyelere',
              icon: Icons.lock_person_outlined,
              backgroundColor: Color(0xFFE0F2FE),
              foregroundColor: Color(0xFF075985),
            ),
          );
        }
      case PostType.job:
        badges.add(
          StatusPill(
            label: post.workType?.label ?? 'İş İlanı',
            icon: Icons.work_rounded,
            backgroundColor: accent.withValues(alpha: 0.12),
            foregroundColor: accent,
          ),
        );
    }
    return badges;
  }

  String? _subtitleLine() {
    switch (post.postType) {
      case PostType.event:
        return post.eventLocationName;
      case PostType.job:
        return post.salaryText;
      case PostType.campaign:
      case PostType.announcement:
        return post.displayDescription.replaceAll('\n', ' ');
    }
  }
}

/// Fotoğrafı olmayan ilanlarda ince çizgi yerine kategoriye özel hafif gradyanlı
/// ve ikonlu şık kapak başlığı.
class _EditorialCoverBanner extends StatelessWidget {
  const _EditorialCoverBanner({
    required this.post,
    required this.accent,
    required this.compact,
  });

  final FeedPost post;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final headerLabel = post.categoryEnum.label;

    return Container(
      height: compact ? 84 : null,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.15),
            accent.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -14,
            child: Icon(
              post.postType.icon,
              size: 86,
              color: accent.withValues(alpha: 0.14),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    post.categoryEnum.icon,
                    color: accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headerLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${post.district}, ${post.cityName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: accent.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
