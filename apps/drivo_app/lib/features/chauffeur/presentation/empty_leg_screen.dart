import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../owner/dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/chauffeur_controller.dart';
import '../domain/chauffeur_entities.dart';
import 'widgets/chauffeur_empty_leg_card.dart';

/// Màn hình Chuyến xe rỗng chiều về liên tỉnh — Empty-Leg 5 vùng (`/r/empty-leg` — WS 3).
///
/// Thực thi nghiêm quy chuẩn NĐ 158/2024 trong nhận diện thương hiệu DRIVO:
/// - CHỈ cho phép `WHOLE_VEHICLE_CHARTER_ONLY` (thuê nguyên xe trọn chuyến).
/// - NGHIÊM CẤM bán ghế lẻ / đi ghép nhiều khách.
/// - Hiển thị bộ lọc tuyến hành lang 5 tỉnh/thành, nhãn `MANUAL_CONCIERGE_PILOT` / `AUTO_MATCH`
///   và đóng khung nguyên bản thẻ [ChauffeurEmptyLegCard].
class EmptyLegScreen extends ConsumerWidget {
  const EmptyLegScreen({super.key});

  static const List<PassengerManifestEntry> _defaultCharterManifest =
      <PassengerManifestEntry>[
        PassengerManifestEntry(
          id: 'pax-el-lead',
          fullName: 'Nguyễn Minh Quân',
          idDocumentMasked: '0790***8912',
          phoneMasked: '090***1122',
          isLeadPassenger: true,
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(emptyLegControllerProvider);
    final controller = ref.read(emptyLegControllerProvider.notifier);
    final localeCode = l10n.isEnglish ? 'en' : 'vi';
    final isAutoMatch =
        state.policy.defaultEmptyLegMatchMode == EmptyLegMatchMode.autoMatch;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.emptyLegServiceTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              const Text(
                'Chiều về liên tỉnh 5 vùng · Bao trọn xe biển vàng',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        body: !state.featureEnabled
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: DrivoEmptyStateCard(
                    icon: Icons.directions_car_outlined,
                    title: 'Chuyến Empty-Leg đang tạm tắt',
                    message: 'Chuyến Empty-Leg đang tắt bởi cờ flag_v20_empty_leg_charter.',
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  DrivoTrustNoticeBanner(
                    key: const Key('empty_leg_whole_vehicle_guard_banner'),
                    tone: DrivoNoticeTone.info,
                    icon: Icons.directions_car_filled_rounded,
                    title: 'WHOLE_VEHICLE_CHARTER_ONLY · NĐ 158/2024',
                    message: l10n.chauffeurWholeVehicleOnlyNotice,
                  ),
                  const SizedBox(height: 12),
                  if (state.errorMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Không thể đặt chuyến Empty-Leg',
                      message: state.errorMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.feedbackMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.check_circle_rounded,
                      title: 'Đặt nguyên xe thành công',
                      message: state.feedbackMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  DrivoSectionCard(
                    title: 'Tuyến hành lang & Chế độ ghép chuyến',
                    subtitle:
                        'Lọc chiều về liên tỉnh theo 5 tỉnh/thành trọng điểm',
                    icon: Icons.alt_route_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            DrivoTripStatusPill(
                              key: const Key('empty_leg_match_mode_badge'),
                              label: isAutoMatch
                                  ? 'AUTO_MATCH · Tự động ghép chuyến'
                                  : 'MANUAL_CONCIERGE_PILOT · Ops Concierge',
                              tone: isAutoMatch
                                  ? DrivoNoticeTone.emerald
                                  : DrivoNoticeTone.info,
                              icon: isAutoMatch
                                  ? Icons.bolt_rounded
                                  : Icons.support_agent_rounded,
                            ),
                            DrivoTripStatusPill(
                              label: '${state.deals.length} chuyến bao trọn xe',
                              tone: DrivoNoticeTone.emerald,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _CorridorFilterPill(
                                  chipKey: const Key('empty_leg_city_ALL'),
                                  label: '5 tỉnh/thành',
                                  selected: state.selectedCityCode == null,
                                  onSelected: () => controller.loadDeals(),
                                ),
                              ),
                              ...state.policy.supportedCityCodes.map(
                                (code) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _CorridorFilterPill(
                                    chipKey: Key('empty_leg_city_$code'),
                                    label: code,
                                    selected: state.selectedCityCode == code,
                                    onSelected: () =>
                                        controller.loadDeals(cityCode: code),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (state.isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: DrivoCheckoutTokens.electricTeal,
                        ),
                      ),
                    )
                  else if (state.deals.isEmpty)
                    DrivoEmptyStateCard(
                      icon: Icons.commute_outlined,
                      title: 'Chưa có chuyến chiều về trên tuyến này',
                      message: 'Thử chọn lại bộ lọc 5 tỉnh/thành để xem toàn bộ chuyến bao trọn xe hiện có.',
                      actionLabel: 'Xem tất cả 5 tỉnh/thành',
                      onAction: controller.loadDeals,
                    )
                  else
                    ...state.deals.map(
                      (deal) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _BrandedEmptyLegCardFrame(
                          child: ChauffeurEmptyLegCard.fromDeal(
                            deal,
                            key: Key('empty_leg_card_${deal.id}'),
                            departureWindowLabel: formatVietnamDateTime(
                              deal.departureWindowStartUtc,
                            ),
                            localeCode: localeCode,
                            onBookCharter: state.isBooking
                                ? null
                                : () => controller.bookWholeVehicleCharter(
                                    deal: deal,
                                    passengers: _defaultCharterManifest,
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _CorridorFilterPill extends StatelessWidget {
  const _CorridorFilterPill({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      key: chipKey,
      selected: selected,
      showCheckmark: false,
      selectedColor: DrivoCheckoutTokens.iceTintBg,
      backgroundColor: DrivoCheckoutTokens.surfaceMuted,
      side: BorderSide(
        color: selected
            ? DrivoCheckoutTokens.electricTeal
            : DrivoCheckoutTokens.cardBorder,
        width: selected ? 1.4 : 1.0,
      ),
      shape: const StadiumBorder(),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected
              ? DrivoCheckoutTokens.electricTealDark
              : DrivoCheckoutTokens.bodyDark,
        ),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}

class _BrandedEmptyLegCardFrame extends StatelessWidget {
  const _BrandedEmptyLegCardFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Theme(
          data: theme.copyWith(
            cardTheme: const CardThemeData(
              color: DrivoCheckoutTokens.surfaceWhite,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
