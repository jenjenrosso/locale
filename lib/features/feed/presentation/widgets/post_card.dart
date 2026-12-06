import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../core/constants/business_categories.dart';
import '../../../../core/utils/date_formatters.dart';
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
  });

  final FeedPost post;
  final VoidCallback onTap;
  final bool isSaved;
  final VoidCallback? onToggleSave;
  final bool showBusinessRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);
    final remaining = DateFormatters.formatRemaining(post.expiresAt);
    final isUrgent =
        post.expiresAt.toUtc().difference(DateTime.now().toUtc()).inHours < 48;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: CachedNetworkImage(
                  imageUrl: post.imageUrl!,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => Container(
                    color: accent.withValues(alpha: 0.08),
                    child: Center(
                      child: Icon(
                        post.postType.icon,
                        color: accent.withValues(alpha: 0.4),
                        size: 36,
                      ),
                    ),
                  ),
                  errorWidget: (_, _, _) => Container(
                    color: accent.withValues(alpha: 0.08),
                    child: Center(
                      child: Icon(
                        post.postType.icon,
                        color: accent.withValues(alpha: 0.5),
                        size: 36,
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                height: 6,
                width: double.infinity,
                color: accent.withValues(alpha: 0.85),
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
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  if (_subtitleLine() != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _subtitleLine()!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (showBusinessRow) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        BusinessAvatar(
                          name: post.businessName,
                          logoUrl: post.businessLogoUrl,
                          radius: 15,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post.businessName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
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
        return post.description.replaceAll('\n', ' ');
    }
  }
}
