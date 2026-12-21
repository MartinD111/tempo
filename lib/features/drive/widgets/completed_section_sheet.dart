import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/automotive_badges.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/spring_press.dart';
import '../../../data/models/drive_state.dart';

/// Spring-animated `Odsek zaključen` frosted glass summary overlay.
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
        // Scrim
        IgnorePointer(
          ignoring: !visible,
          child: GestureDetector(
            onTap: onClose,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 450),
              opacity: visible ? 1.0 : 0.0,
              child: Container(
                color: const Color.fromRGBO(0, 0, 0, 0.45),
              ),
            ),
          ),
        ),
        // Bottom glass dialog
        Align(
          alignment: Alignment.bottomCenter,
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 650),
              curve: const Cubic(0.34, 1.3, 0.64, 1.0),
              offset: visible ? Offset.zero : const Offset(0, 1.25),
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottomInset),
                child: GlassSurface(
                  borderRadius: 32,
                  blurSigma: 30,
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
                                width: 40,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: glass.track,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'ODSEK ZAKLJUČEN',
                              style: AppTypography.heroLabel(glass.sub),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${s.section.highway} ${s.section.routeArrowName}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: glass.text,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Končno povprečje',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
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
                                          style: AppTypography.sheetFinalNumber(
                                            sem.text,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'km/h',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: glass.sub,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Column(
                                  children: <Widget>[
                                    SpeedLimitSign(
                                      limitKmh: s.section.speedLimitKmh,
                                      diameter: 56,
                                      borderWidth: 6,
                                      fontSize: 19,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'omejitev',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: glass.sub,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Container(
                                  height: 34,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sem.soft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: sem.line,
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    withinLimit
                                        ? 'V okviru omejitve'
                                        : 'Prekoračitev',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: sem.text,
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.lock_outline_rounded,
                                      size: 13,
                                      color: glass.sub,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Shranjeno lokalno',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: glass.sub,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SpringPress(
                              onTap: onClose,
                              semanticLabel: 'Zapri povzetek odseka',
                              child: Container(
                                height: 52,
                                decoration: BoxDecoration(
                                  color: glass.text,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Zapri',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: glass.bg,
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
