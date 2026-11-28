import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Thẻ buổi tập đã hoàn thành có thể thu gọn / mở rộng mượt mà (60fps)
/// theo phong cách Dark Athletic Minimalism, tối ưu cho màn hình 360px+.
class CollapsibleCompletedSessionCard extends StatelessWidget {
  final String dayOfWeek;
  final int sessionNumber;
  final int exerciseCount;
  final int totalSets;
  final String compactDateLabel;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final Widget expandedBody;
  final Widget? trailingMenu;

  const CollapsibleCompletedSessionCard({
    super.key,
    required this.dayOfWeek,
    required this.sessionNumber,
    required this.exerciseCount,
    required this.totalSets,
    required this.compactDateLabel,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.expandedBody,
    this.trailingMenu,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isExpanded ? AppColors.bgCard : const Color(0xFF131C19),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.statusSuccess.withOpacity(isExpanded ? 0.48 : 0.28),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onToggleExpand,
                splashColor: AppColors.statusSuccess.withOpacity(0.12),
                highlightColor: AppColors.statusSuccess.withOpacity(0.06),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bgInput,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color:
                                      AppColors.statusSuccess.withOpacity(0.45),
                                  width: 1.0,
                                ),
                              ),
                              child: Text(
                                dayOfWeek,
                                style: const TextStyle(
                                  color: AppColors.statusSuccess,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Buổi $sessionNumber',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.statusSuccess
                                              .withOpacity(0.14),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: AppColors.statusSuccess
                                                .withOpacity(0.45),
                                            width: 0.9,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.check_circle_rounded,
                                              size: 11,
                                              color: AppColors.statusSuccess,
                                            ),
                                            SizedBox(width: 3),
                                            Text(
                                              'ĐÃ TẬP',
                                              style: TextStyle(
                                                color: AppColors.statusSuccess,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2.5),
                                  Text(
                                    '$exerciseCount bài • $totalSets sets • $compactDateLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isExpanded && trailingMenu != null) ...[
                            trailingMenu!,
                            const SizedBox(width: 2),
                          ],
                          Tooltip(
                            message: isExpanded
                                ? 'Thu gọn buổi tập'
                                : 'Mở rộng chi tiết buổi tập',
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    AppColors.statusSuccess.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      AppColors.statusSuccess.withOpacity(0.35),
                                  width: 1.0,
                                ),
                              ),
                              child: AnimatedRotation(
                                turns: isExpanded ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AppColors.statusSuccess,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: isExpanded
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(
                              color: AppColors.borderCard,
                              height: 1,
                            ),
                            const SizedBox(height: 12),
                            expandedBody,
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
