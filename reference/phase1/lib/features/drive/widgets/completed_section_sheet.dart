import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/slovenian_formatters.dart';
import '../../../core/widgets/automotive_badges.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/spring_press.dart';
import '../../../data/models/drive_state.dart';

/// Native iOS `Odsek zaključen` summary overlay sheet with transparent formula readout.
class CompletedSectionSheet extends StatelessWidget {
  const CompletedSectionSheet({
    super.key,
    required this.visible,
    required this.summary,
    required this.onClose,
  });

  final bool visible;
  final CompletedSectionSummary? summary;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final s = summary;

    final status = s?.status ?? SpeedStatus.safe;
    final sem = glass.semantic(status);
    final withinLimit = s?.isWithinLimit ?? true;

    return Stack(
      children: <Widget>[
        IgnorePointer(
          ignoring: !visible,
          child: GestureDetector(
            onTap: onClose,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 360),
              opacity: visible ? 1.0 : 0.0,
              child: Container(
                color: const Color.fromRGBO(0, 0, 0, 0.48),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 480),
              curve: const Cubic(0.32, 0.72, 0.0, 1.0),
              offset: visible ? Offset.zero : const Offset(0, 1.25),
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottomInset),
                child: GlassSurface(
                  borderRadius: 30,
                  blurSigma: 28,
                  color: glass.sheet,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.35),
                      blurRadius: 40,
                      offset: Offset(0, -10),
                    ),
                  ],
                  child: s == null
                      ? const SizedBox.shrink()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Center(
                              child: Container(
                                width: 38,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: glass.tert,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'ODSEK ZAKLJUČEN',
                                        style: AppTypography.heroLabel(
                                          sem.text,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: <Widget>[
                                          HighwayBadge(
                                            highway: s.section.highway,
                                            height: 22,
                                            fontSize: 11,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              s.section.routeArrowName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w700,
                                                color: glass.text,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SpeedLimitSign(
                                  limitKmh: s.section.speedLimitKmh,
                                  diameter: 46,
                                  borderWidth: 5,
                                  fontSize: 16,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: glass.bg,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: glass.border,
                                  width: 0.75,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Končno povprečje',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: glass.sub,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: <Widget>[
                                          Text(
                                            '${s.roundedAvgKmh}',
                                            style:
                                                AppTypography.sheetFinalNumber(
                                              sem.text,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'km/h',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: glass.sub,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            withinLimit
                                                ? LucideIcons.circleCheck
                                                : LucideIcons.triangleAlert,
                                            size: 14,
                                            color: sem.text,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            withinLimit
                                                ? 'V omejitvi'
                                                : 'Prekoračitev',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: sem.text,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${SlovenianFormatters.km1(s.section.lengthKm)} km ÷ ${SlovenianFormatters.durationMinSec(s.durationSeconds)}',
                                        style: AppTypography.tabularBody(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: glass.sub,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  LucideIcons.lock,
                                  size: 12,
                                  color: glass.sub,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Shranjeno samo v tej napravi',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: glass.sub,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SpringPress(
                              onTap: onClose,
                              semanticLabel: 'Zapri povzetek odseka',
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: glass.blue,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  'Zapri',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
