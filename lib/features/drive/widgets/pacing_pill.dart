import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/pacing_calculator.dart';

/// Clean native iOS pacing & tunnel guidance banner with Lucide icons
/// (solid iOS red when over limit, calm tinted surface when safe/borderline/tunnel).
class PacingPill extends StatelessWidget {
  const PacingPill({
    super.key,
    required this.pacing,
    required this.status,
    required this.inTunnelDropout,
  });

  final PacingGuidance pacing;
  final SpeedStatus status;
  final bool inTunnelDropout;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final semantic = glass.semantic(
      inTunnelDropout ? SpeedStatus.warn : status,
    );
    final isSolidOver = !inTunnelDropout && pacing.isOverLimit;

    final IconData icon;
    final String text;

    if (inTunnelDropout) {
      icon = LucideIcons.mountain;
      text = 'Predor · ura teče naprej';
    } else if (pacing.isOverLimit) {
      icon = LucideIcons.arrowDown;
      text = pacing.isRecoverable
          ? 'Za varno povprečje vozi ${pacing.targetSpeedKmh} km/h'
          : 'Prekoračitev neizogibna · zmanjšaj';
    } else if (status == SpeedStatus.warn) {
      icon = LucideIcons.triangleAlert;
      text = 'Na meji omejitve · +${pacing.reserveKmh} km/h rezerve';
    } else {
      icon = LucideIcons.circleCheck;
      text = 'V varnem območju · +${pacing.reserveKmh} km/h rezerve';
    }

    final Color bgColor = isSolidOver ? semantic.base : semantic.soft;
    final Color fgColor = isSolidOver ? Colors.white : semantic.text;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 360),
      curve: const Cubic(0.32, 0.72, 0.0, 1.0),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 17, color: fgColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabularBody(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
          if (isSolidOver) ...<Widget>[
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.volume2,
              size: 16,
              color: Colors.white,
            ),
          ],
        ],
      ),
    );
  }
}
