import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/vehicle_detail_notifier.dart';
import '../domain/vehicle_detail_entities.dart';
import 'widgets/sticky_booking_bottom_bar.dart';
import 'widgets/structured_chat_and_virtual_call_sheets.dart';
import 'widgets/surcharge_and_insurance_sheets.dart';
import 'widgets/transparent_price_card.dart';
import 'widgets/vehicle_deposit_banner.dart';
import 'widgets/vehicle_owner_card.dart';
import 'widgets/vehicle_photo_carousel.dart';

/// Màn hình Chi tiết xe Material 3 (`/r/vehicles/:vehicleId`):
/// - Đồng bộ 1:1 bố cục chuẩn DRIVO (AppBar trắng phẳng, Carousel 6 góc vector offline-first,
///   thẻ Zero Cọc/TGTT động từ máy chủ, thông số & biển số che 2 số cuối, Chủ xe BR-09,
///   tiện nghi BR-13, Bảng tính giá minh bạch All-in 2 lớp, bản đồ mờ P2P Thảo Điền,
///   3 cam kết MIC BR-04 / hủy 1h BR-02 / nghiệm thu 16+ điểm BR-06 và thanh đặt xe cố định BR-01).
class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({required this.vehicleId, super.key});

  final String vehicleId;

  IconData _amenityIcon(VehicleAmenityIconKey key) => switch (key) {
    VehicleAmenityIconKey.camera360 => Icons.videocam_outlined,
    VehicleAmenityIconKey.appleCarPlay => Icons.phone_iphone_rounded,
    VehicleAmenityIconKey.evChargingStation => Icons.bolt_rounded,
    VehicleAmenityIconKey.vietmap => Icons.map_outlined,
    VehicleAmenityIconKey.rearSensor => Icons.sensors_rounded,
    VehicleAmenityIconKey.etcCard => Icons.credit_card_outlined,
    VehicleAmenityIconKey.smartKey => Icons.key_outlined,
    VehicleAmenityIconKey.sunroof => Icons.wb_sunny_outlined,
    VehicleAmenityIconKey.blindSpot => Icons.visibility_outlined,
    VehicleAmenityIconKey.cruiseControl => Icons.speed_rounded,
  };

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    router?.go('/r/explore');
  }

  void _navigateToCheckout(BuildContext context, VehicleDetailState state) {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final vehicleParam = Uri.encodeComponent(state.detail.id);
    final quoteParam = Uri.encodeComponent(state.pricingQuote.priceQuoteId);
    unawaited(
      router.push(
        '/r/booking/checkout?vehicleId=$vehicleParam&priceQuoteId=$quoteParam',
      ),
    );
  }

  Future<void> _showMoreOptionsSheet(
    BuildContext context,
    VehicleDetailState state,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: DrivoDetailTokens.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DrivoDetailTokens.outlineBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Tùy chọn cho ${state.detail.vehicleCode}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoDetailTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    color: DrivoDetailTokens.electricTealDark,
                  ),
                  title: const Text('Xem Bảng trần phụ phí (BR-03)'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(
                      showSurchargeCapsSheet(
                        context,
                        quote: state.pricingQuote,
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.verified_user_outlined,
                    color: DrivoDetailTokens.electricTealDark,
                  ),
                  title: const Text(
                    'Điều khoản & Loại trừ Bảo hiểm MIC (BR-04)',
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(
                      showInsuranceExclusionsSheet(
                        context,
                        quote: state.pricingQuote,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(vehicleDetailNotifierProvider(vehicleId));
    final notifier = ref.read(
      vehicleDetailNotifierProvider(vehicleId).notifier,
    );
    final detail = state.detail;
    final quote = state.pricingQuote;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoDetailTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoDetailTokens.surfaceWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleSpacing: 0,
          leading: IconButton(
            key: const Key('vehicle_back_btn'),
            tooltip: 'Quay lại',
            icon: const Icon(
              Icons.arrow_back_rounded,
              size: 22,
              color: DrivoDetailTokens.deepNavy,
            ),
            onPressed: () => _navigateBack(context),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Chi tiết xe',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: DrivoDetailTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                detail.vehicleCode,
                key: const Key('vehicle_detail_code'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoDetailTokens.mutedGray,
                  height: 1.2,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            IconButton(
              key: const Key('vehicle_share_btn'),
              tooltip: 'Chia sẻ xe',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              icon: const Icon(
                Icons.share_outlined,
                size: 22,
                color: DrivoDetailTokens.deepNavy,
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Đã sao chép liên kết ${detail.displayName} (${detail.vehicleCode}).',
                    ),
                  ),
                );
              },
            ),
            IconButton(
              key: const Key('vehicle_favorite_btn'),
              tooltip: state.isFavorite ? 'Bỏ lưu xe' : 'Lưu xe yêu thích',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              icon: Icon(
                state.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 22,
                color: state.isFavorite
                    ? const Color(0xFFEF4444)
                    : DrivoDetailTokens.deepNavy,
              ),
              onPressed: notifier.toggleFavorite,
            ),
            IconButton(
              key: const Key('vehicle_more_btn'),
              tooltip: 'Tùy chọn thêm',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: const EdgeInsets.only(left: 4, right: 10),
              icon: const Icon(
                Icons.more_vert_rounded,
                size: 22,
                color: DrivoDetailTokens.deepNavy,
              ),
              onPressed: () => unawaited(_showMoreOptionsSheet(context, state)),
            ),
          ],
        ),
        body: SingleChildScrollView(
          key: const Key('vehicle_detail_scroll'),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 1. Hero 6-Angle Gallery Carousel (full-bleed 215dp)
              VehiclePhotoCarousel(
                illustrationModel: detail.illustrationModel,
                photos: detail.photos,
                currentIndex: state.currentPhotoIndex,
                fuelBadgeLabel: detail.fuelBadgeLabel,
                depositBadgeText: quote.depositPolicy.heroBadgeText,
                isZeroDepositEligible:
                    quote.depositPolicy.isZeroDepositEligible,
                onPageChanged: notifier.setPhotoIndex,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // 2. Title, Daily Price & Rating
                    Text(
                      detail.displayName,
                      key: const Key('vehicle_detail_title'),
                      style: const TextStyle(
                        fontSize: 19.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: DrivoDetailTokens.deepNavy,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(
                            text: detail.dailyDisplayPrice.format(),
                            style: const TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoDetailTokens.electricTealDark,
                            ),
                          ),
                          const TextSpan(
                            text: ' / ngày',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: DrivoDetailTokens.mutedGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: <Widget>[
                        Text(
                          detail.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: DrivoDetailTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: DrivoDetailTokens.starAmber,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '(${detail.tripCount} chuyến) • ${detail.responseLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                              color: DrivoDetailTokens.mutedGray,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // 3. Deposit / Zero-Cọc Trust Banner (Server-driven BR-11)
                    const SizedBox(height: 12),
                    VehicleDepositBanner(depositPolicy: quote.depositPolicy),

                    // 4. Tech Specs & Masked Plate Subline
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final spec in detail.specs)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5.5,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoDetailTokens.chipSurface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: DrivoDetailTokens.cardBorder,
                              ),
                            ),
                            child: Text(
                              spec.label,
                              style: const TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w500,
                                color: DrivoDetailTokens.bodyDark,
                                height: 1.15,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      detail.techSubline,
                      key: const Key('vehicle_tech_subline'),
                      style: const TextStyle(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w400,
                        color: DrivoDetailTokens.mutedGray,
                        height: 1.35,
                      ),
                    ),

                    // 5. Owner Profile & Anti-Bypass Communication (BR-09)
                    const SizedBox(height: 14),
                    VehicleOwnerCard(
                      owner: detail.owner,
                      onTapChat: () => unawaited(
                        showStructuredChatSheet(context, detail: detail),
                      ),
                      onTapCall: () => unawaited(
                        showVirtualCallDialog(context, detail: detail),
                      ),
                    ),

                    // 6. Amenities (BR-13)
                    const SizedBox(height: 16),
                    const Text(
                      'Tiện nghi trên xe',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoDetailTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: <Widget>[
                        for (final amenity in detail.amenities)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoDetailTokens.chipSurface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: DrivoDetailTokens.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  _amenityIcon(amenity.iconKey),
                                  size: 14,
                                  color: DrivoDetailTokens.bodySlate,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  amenity.label,
                                  style: const TextStyle(
                                    fontSize: 11.8,
                                    fontWeight: FontWeight.w500,
                                    color: DrivoDetailTokens.bodyDark,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),

                    // 7. Transparent Price Card (All-in 2-layer + BR-03 + BR-04)
                    const SizedBox(height: 16),
                    TransparentPriceCard(
                      quote: quote,
                      transparentPricingNote: l10n.transparentPricingNote,
                      onTapSurchargeCaps: () => unawaited(
                        showSurchargeCapsSheet(context, quote: quote),
                      ),
                      onTapInsuranceInfo: () => unawaited(
                        showInsuranceExclusionsSheet(context, quote: quote),
                      ),
                    ),

                    // 8. P2P Blurred Pickup Location
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        const DrivoP2pBlurMiniMap(size: 54, borderRadius: 12),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Nhận xe tại:',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: DrivoDetailTokens.mutedGray,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                detail.pickupAreaAddress,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: DrivoDetailTokens.deepNavy,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                detail.pickupPrivacyHint,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w400,
                                  color: DrivoDetailTokens.mutedGray,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // 9. 3 Policy Commitments (BR-04 MIC, BR-02 1h grace >=24h, BR-06 16+ point handover)
                    const SizedBox(height: 14),
                    InkWell(
                      key: const Key('vehicle_policy_mic_row'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => unawaited(
                        showInsuranceExclusionsSheet(context, quote: quote),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.verified_user_outlined,
                                size: 16,
                                color: DrivoDetailTokens.deepNavy,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                    fontSize: 12.4,
                                    fontWeight: FontWeight.w500,
                                    color: DrivoDetailTokens.bodyDark,
                                    height: 1.35,
                                  ),
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text:
                                          'Bảo hiểm vật chất MIC theo chuyến ',
                                    ),
                                    TextSpan(
                                      text: '(Xem điều khoản & loại trừ)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color:
                                            DrivoDetailTokens.electricTealDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _PolicyCommitmentLine(
                      icon: Icons.block_rounded,
                      text: state.cancelGracePolicyLabel,
                    ),
                    const SizedBox(height: 8),
                    _PolicyCommitmentLine(
                      icon: Icons.fact_check_outlined,
                      text: state.handoverPolicyLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: StickyBookingBottomBar(
          quote: quote,
          eligibility: state.licenseEligibility,
          onBookNow: () => _navigateToCheckout(context, state),
        ),
      ),
    );
  }
}

class _PolicyCommitmentLine extends StatelessWidget {
  const _PolicyCommitmentLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: DrivoDetailTokens.deepNavy),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.4,
              fontWeight: FontWeight.w500,
              color: DrivoDetailTokens.bodyDark,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
