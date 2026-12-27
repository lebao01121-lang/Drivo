import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/guarantee_entities.dart';

/// Thẻ dòng thời gian vòng đời lệnh phong tỏa thẻ Pre-auth 3DS2
/// (`Đang phong tỏa -> Đã giải tỏa / Khấu trừ`), dựng trực quan dạng chấm nối dọc
/// kèm thẻ mã phiên / MIT Consent / thẻ đã token hóa và nút mô phỏng DEV Sandbox.
class PreauthLifecycleTimelineCard extends StatelessWidget {
  const PreauthLifecycleTimelineCard({
    required this.session,
    required this.isDev,
    required this.isBusy,
    required this.onSimulateAuthorizedHold,
    required this.onSimulateRelease,
    super.key,
  });

  final PreauthSessionEntity session;
  final bool isDev;
  final bool isBusy;
  final VoidCallback onSimulateAuthorizedHold;
  final VoidCallback onSimulateRelease;

  @override
  Widget build(BuildContext context) {
    final statusVisual = _statusVisual(session.status);

    return DrivoSectionCard(
      key: const Key('guarantee_preauth_timeline_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: statusVisual.backgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: statusVisual.borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    statusVisual.icon,
                    size: 19,
                    color: statusVisual.accentColor,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Trạng thái phong tỏa: ${session.status.labelVi}',
                        key: const Key('guarantee_preauth_status_text'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: statusVisual.titleColor,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Trạng thái cổng PSP: ${session.status.apiValue}',
                        style: const TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                          color: DrivoCheckoutTokens.bodySlate,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _MetaPill(
                  icon: Icons.tag_rounded,
                  text: 'Mã phiên: ${session.preauthId}',
                ),
                if (session.mitConsentId != null)
                  _MetaPill(
                    icon: Icons.verified_outlined,
                    text: 'MIT Consent: ${session.mitConsentId}',
                  ),
                if (session.cardTokenMasked != null)
                  _MetaPill(
                    icon: Icons.credit_card_outlined,
                    text: 'Thẻ đã token hóa: ${session.cardTokenMasked}',
                    isAccent: true,
                  ),
              ],
            ),
          ),
          const Divider(height: 22, color: DrivoCheckoutTokens.cardBorder),
          const Text(
            'Dòng thời gian đối soát Pre-auth',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < session.timeline.length; i++)
            _TimelineRow(
              event: session.timeline[i],
              isLast: i == session.timeline.length - 1,
              accentColor: _statusVisual(session.timeline[i].status).dotColor,
            ),
          if (isDev) ...<Widget>[
            const Divider(height: 20, color: DrivoCheckoutTokens.cardBorder),
            const Text(
              'DEV Sandbox · Mô phỏng sự kiện IPN từ cổng 3DS2',
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w700,
                color: DrivoCheckoutTokens.mutedGray,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonal(
                  key: const Key('guarantee_sim_3ds_hold_btn'),
                  onPressed: isBusy ? null : onSimulateAuthorizedHold,
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoCheckoutTokens.iceTintBg,
                    foregroundColor: DrivoCheckoutTokens.electricTealDark,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Sandbox 3DS2 -> Đang phong tỏa'),
                ),
                OutlinedButton(
                  key: const Key('guarantee_sim_release_btn'),
                  onPressed: isBusy ? null : onSimulateRelease,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DrivoCheckoutTokens.emeraldDark,
                    side: const BorderSide(
                      color: DrivoCheckoutTokens.emeraldGreen,
                      width: 1.2,
                    ),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Giải tỏa hạn mức'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  _PreauthStatusVisual _statusVisual(PreauthLifecycleStatus status) {
    return switch (status) {
      PreauthLifecycleStatus.voidedReleased => const _PreauthStatusVisual(
        backgroundColor: DrivoCheckoutTokens.emeraldSoftBg,
        borderColor: DrivoCheckoutTokens.emeraldSoftBorder,
        accentColor: DrivoCheckoutTokens.emeraldGreen,
        titleColor: DrivoCheckoutTokens.emeraldDark,
        dotColor: DrivoCheckoutTokens.emeraldGreen,
        icon: Icons.check_circle_outline_rounded,
      ),
      PreauthLifecycleStatus.authorizedHold => const _PreauthStatusVisual(
        backgroundColor: DrivoCheckoutTokens.iceTintBg,
        borderColor: DrivoCheckoutTokens.electricTeal,
        accentColor: DrivoCheckoutTokens.electricTealDark,
        titleColor: DrivoCheckoutTokens.deepNavy,
        dotColor: DrivoCheckoutTokens.electricTeal,
        icon: Icons.lock_clock_outlined,
      ),
      PreauthLifecycleStatus.expiryWarning => const _PreauthStatusVisual(
        backgroundColor: DrivoCheckoutTokens.warningAmberBg,
        borderColor: DrivoCheckoutTokens.warningAmberBorder,
        accentColor: DrivoCheckoutTokens.warningAmberText,
        titleColor: DrivoCheckoutTokens.warningAmberText,
        dotColor: DrivoCheckoutTokens.warningAmberText,
        icon: Icons.warning_amber_rounded,
      ),
      PreauthLifecycleStatus.captured => const _PreauthStatusVisual(
        backgroundColor: DrivoCheckoutTokens.infoBlueBg,
        borderColor: Color(0xFFBAE6FD),
        accentColor: DrivoCheckoutTokens.infoBlueText,
        titleColor: DrivoCheckoutTokens.infoBlueText,
        dotColor: DrivoCheckoutTokens.infoBlueText,
        icon: Icons.receipt_long_outlined,
      ),
      PreauthLifecycleStatus.hostedPending ||
      PreauthLifecycleStatus.idle => const _PreauthStatusVisual(
        backgroundColor: DrivoCheckoutTokens.surfaceMuted,
        borderColor: DrivoCheckoutTokens.cardBorder,
        accentColor: DrivoCheckoutTokens.electricTealDark,
        titleColor: DrivoCheckoutTokens.deepNavy,
        dotColor: DrivoCheckoutTokens.electricTealDark,
        icon: Icons.hourglass_bottom_rounded,
      ),
    };
  }
}

class _PreauthStatusVisual {
  const _PreauthStatusVisual({
    required this.backgroundColor,
    required this.borderColor,
    required this.accentColor,
    required this.titleColor,
    required this.dotColor,
    required this.icon,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color accentColor;
  final Color titleColor;
  final Color dotColor;
  final IconData icon;
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    this.isAccent = false,
  });

  final IconData icon;
  final String text;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isAccent
            ? DrivoCheckoutTokens.emeraldBadgeBg
            : DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isAccent
              ? DrivoCheckoutTokens.emeraldSoftBorder
              : DrivoCheckoutTokens.cardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            icon,
            size: 13,
            color: isAccent
                ? DrivoCheckoutTokens.emeraldDark
                : DrivoCheckoutTokens.electricTealDark,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: isAccent
                    ? DrivoCheckoutTokens.emeraldDark
                    : DrivoCheckoutTokens.bodyDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.event,
    required this.isLast,
    required this.accentColor,
  });

  final PreauthTimelineEvent event;
  final bool isLast;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Column(
              children: <Widget>[
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: DrivoCheckoutTokens.surfaceWhite,
                      width: 2,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.28),
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: DrivoCheckoutTokens.cardBorder,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 2 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                    ),
                    child: Text(
                      event.status.apiValue,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.descriptionVi,
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w500,
                      color: DrivoCheckoutTokens.bodyDark,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
