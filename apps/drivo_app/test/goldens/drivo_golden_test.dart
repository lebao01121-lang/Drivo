import 'package:alchemist/alchemist.dart';
import 'package:drivo_app/features/b2b_driver/b2b_driver_feature_exports.dart';
import 'package:drivo_app/features/chauffeur/chauffeur_feature_exports.dart';
import 'package:drivo_app/features/handover/domain/entities/handover_entities.dart';
import 'package:drivo_app/features/handover/presentation/handover_report_card.dart';
import 'package:drivo_app/features/key_access/presentation/digital_key_tier2_card.dart';
import 'package:drivo_app/features/micro_claim/domain/entities/micro_claim_entities.dart';
import 'package:drivo_app/features/micro_claim/presentation/micro_claim_chat_card.dart';
import 'package:drivo_app/features/offer/domain/entities/offer_entities.dart';
import 'package:drivo_app/features/offer/presentation/offer_chat_card.dart';
import 'package:drivo_app/features/owner/owner_feature_exports.dart';
import 'package:drivo_app/features/passport_kyc/domain/passport_kyc_entities.dart';
import 'package:drivo_app/features/passport_kyc/presentation/passport_kyc_card.dart';
import 'package:drivo_app/features/renter/guarantee/domain/guarantee_entities.dart';
import 'package:drivo_app/features/renter/guarantee/presentation/guarantee_selector_card.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _themedBox({
  required DrivoUiRole role,
  required Brightness brightness,
  required Widget child,
  double textScale = 1.0,
}) {
  return Builder(
    builder: (context) {
      // Bảo toàn font `'Ahem'` của Alchemist `CiGoldensConfig(obscureText: true)`
      // để kích thước chữ & bố cục đồng nhất giữa Windows và Ubuntu CI.
      final inheritedFont = Theme.of(context).textTheme.bodyMedium?.fontFamily;
      var roleTheme = DrivoTheme.forRole(role, brightness: brightness);
      if (inheritedFont != null && inheritedFont.isNotEmpty) {
        roleTheme = roleTheme.copyWith(
          textTheme: roleTheme.textTheme.apply(fontFamily: inheritedFont),
          primaryTextTheme: roleTheme.primaryTextTheme.apply(
            fontFamily: inheritedFont,
          ),
        );
      }
      return MediaQuery(
        data: MediaQueryData(
          size: const Size(380, 640),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Theme(
          data: roleTheme,
          child: Material(
            child: SizedBox(
              width: 360,
              child: Padding(padding: const EdgeInsets.all(8), child: child),
            ),
          ),
        ),
      );
    },
  );
}

void main() {
  group('Alchemist Golden Tests — Drivo MVP Design System', () {
    goldenTest(
      'DrivoRoleBanner 2 vai trò (Khách thuê / Chủ xe · Sáng / Tối)',
      fileName: 'drivo_role_banner_dual_role',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'Renter · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: DrivoRoleBanner(
                activeRole: DrivoUiRole.renter,
                onSwitchRole: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Owner · Light',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              child: DrivoRoleBanner(
                activeRole: DrivoUiRole.owner,
                onSwitchRole: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Renter · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: DrivoRoleBanner(
                activeRole: DrivoUiRole.renter,
                onSwitchRole: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Owner · Dark · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.dark,
              textScale: 1.35,
              child: DrivoRoleBanner(
                activeRole: DrivoUiRole.owner,
                onSwitchRole: () {},
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'DrivoAllInPriceCard 2 lớp (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'drivo_all_in_price_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Light · 1.0x',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: const DrivoAllInPriceCard(
                dailyAllInPrice: Money.vnd(990000),
                tripTotalPrice: Money.vnd(2970000),
                days: 3,
                rentalBasePrice: Money.vnd(2550000),
                serviceFeePrice: Money.vnd(153000),
                insuranceFeePrice: Money.vnd(270000),
                securityDepositPrice: Money.vnd(15000000),
                fineHold30dPrice: Money.vnd(2000000),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Dark · 1.0x',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: const DrivoAllInPriceCard(
                dailyAllInPrice: Money.vnd(990000),
                tripTotalPrice: Money.vnd(2970000),
                days: 3,
                rentalBasePrice: Money.vnd(2550000),
                serviceFeePrice: Money.vnd(153000),
                insuranceFeePrice: Money.vnd(270000),
                deliveryFeePrice: Money.vnd(120000),
                securityDepositPrice: Money.vnd(15000000),
                fineHold30dPrice: Money.vnd(2000000),
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Light · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const DrivoAllInPriceCard(
                dailyAllInPrice: Money.vnd(1200000),
                tripTotalPrice: Money.vnd(3600000),
                days: 3,
                rentalBasePrice: Money.vnd(3150000),
                serviceFeePrice: Money.vnd(189000),
                insuranceFeePrice: Money.vnd(270000),
                securityDepositPrice: Money.vnd(15000000),
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'DrivoHandoverSummaryCard biên bản 16+ điểm (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'drivo_handover_summary_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Check-in 16/16 · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: const DrivoHandoverSummaryCard(
                bookingCode: 'BK-2026-001',
                handoverTypeLabel: 'CHECK_IN',
                capturedPoints: 16,
                requiredPoints: 16,
                odoKm: 24500,
                energyLabel: 'Pin EV: 88% SoC',
                sha256Preview: '9f86d081884c7d65...',
                serverTimestampLabel: '2026-12-20 09:00 UTC+7',
                isMockedGps: false,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Check-out + Refund · Dark',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.dark,
              child: const DrivoHandoverSummaryCard(
                bookingCode: 'BK-2026-001',
                handoverTypeLabel: 'CHECK_OUT',
                capturedPoints: 16,
                requiredPoints: 16,
                odoKm: 25120,
                energyLabel: 'EV SoC: 62%',
                sha256Preview: '4e07408562bedb8b...',
                serverTimestampLabel: '2026-12-23 09:05 UTC+7',
                isMockedGps: false,
                totalSurcharge: Money.vnd(185000),
                depositRefundNow: Money.vnd(12815000),
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · MOCK GPS Flag · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const DrivoHandoverSummaryCard(
                bookingCode: 'BK-2026-009',
                handoverTypeLabel: 'CHECK_IN',
                capturedPoints: 16,
                requiredPoints: 16,
                odoKm: 18300,
                energyLabel: 'Xăng: 100%',
                sha256Preview: 'e3b0c44298fc1c14...',
                serverTimestampLabel: '2026-12-24 10:15 UTC+7',
                isMockedGps: true,
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'HandoverReportCard biên bản 16+ điểm kèm Video WORM & Fine Hold (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'handover_report_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Check-in + Video WORM · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: const HandoverReportCard(
                bookingCode: 'BK-2026-101',
                handoverType: HandoverType.checkIn,
                capturedPoints: 16,
                odoKm: 24500,
                energyLabel: 'Pin EV: 85% SoC',
                sha256Preview: 'a1b2c3d4e5f60718...',
                videoSha256Preview: 'f9e8d7c6b5a43210...',
                serverTimestampLabel: '2026-12-20 09:00 UTC+7',
                isMockedGps: false,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Check-out + Fine Hold 30d · Dark',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.dark,
              child: const HandoverReportCard(
                bookingCode: 'BK-2026-101',
                handoverType: HandoverType.checkOut,
                capturedPoints: 16,
                odoKm: 25180,
                energyLabel: 'EV SoC: 60%',
                sha256Preview: '9876543210abcdef...',
                serverTimestampLabel: '2026-12-23 09:10 UTC+7',
                isMockedGps: false,
                totalSurcharge: Money.vnd(220000),
                depositRefundNow: Money.vnd(12780000),
                fineHold30d: Money.vnd(2000000),
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Large Text 1.35x · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const HandoverReportCard(
                bookingCode: 'BK-2026-102',
                handoverType: HandoverType.checkOut,
                capturedPoints: 16,
                odoKm: 19420,
                energyLabel: 'Xăng: 75%',
                sha256Preview: '1234abcd5678ef90...',
                videoSha256Preview: 'deadbeef00112233...',
                serverTimestampLabel: '2026-12-25 18:30 UTC+7',
                isMockedGps: false,
                depositRefundNow: Money.vnd(13000000),
                fineHold30d: Money.vnd(2000000),
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V1.5 GuaranteeSelectorCard Pre-auth / Cọc theo Trust Score (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v15_guarantee_selector_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Tier A Pre-auth · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: const GuaranteeSelectorCard(
                selectedMethod: GuaranteeMethod.cardPreauth,
                options: GuaranteeOptionsSummary(
                  tgttDepositVnd: 15000000,
                  cardPreauthHoldVnd: 9000000,
                  maxPreauthHoldDays: 7,
                  preauthAllowedForTripDuration: true,
                  zeroDepositEligible: false,
                  zeroDepositMissingReasons: <String>['SHADOW_MODE'],
                  trustTier: TrustTierLevel.tierA,
                  isTrustScoreLiveMode: false,
                ),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Tier S Zero-Deposit LIVE · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: const GuaranteeSelectorCard(
                selectedMethod: GuaranteeMethod.zeroDepositWaiver,
                localeCode: 'en',
                options: GuaranteeOptionsSummary(
                  tgttDepositVnd: 0,
                  cardPreauthHoldVnd: 4500000,
                  maxPreauthHoldDays: 7,
                  preauthAllowedForTripDuration: true,
                  zeroDepositEligible: true,
                  zeroDepositMissingReasons: <String>[],
                  trustTier: TrustTierLevel.tierS,
                  isTrustScoreLiveMode: true,
                ),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Large Text 1.35x · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const GuaranteeSelectorCard(
                selectedMethod: GuaranteeMethod.tgttBankDeposit,
                options: GuaranteeOptionsSummary(
                  tgttDepositVnd: 15000000,
                  cardPreauthHoldVnd: 10000000,
                  maxPreauthHoldDays: 7,
                  preauthAllowedForTripDuration: true,
                  zeroDepositEligible: false,
                  zeroDepositMissingReasons: <String>['Tier C'],
                  trustTier: TrustTierLevel.tierC,
                  isTrustScoreLiveMode: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V1.5 OwnerPnlDashboardCard báo cáo Lãi/Lỗ theo xe (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v15_owner_pnl_dashboard_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Light · 1.0x',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              child: const OwnerPnlDashboardCard(
                vehicleTitle: 'Mitsubishi Xpander AT',
                licensePlate: '51K-882.19',
                periodLabel: '12/2026',
                branchName: 'Chi nhánh Quận 7',
                onPlatformRevenue: Money.vnd(18500000),
                offPlatformRevenue: Money.vnd(6200000),
                platformCommission: Money.vnd(1110000),
                withholdingTaxNd117: Money.vnd(1850000),
                operatingCosts: Money.vnd(3400000),
                netProfit: Money.vnd(18340000),
                utilizationPercent: 76.7,
                bookedDays: 23,
                availableDays: 30,
                tripsCount: 8,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Dark · 1.0x',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.dark,
              child: const OwnerPnlDashboardCard(
                vehicleTitle: 'VinFast VF 8 Eco EV',
                licensePlate: '30K-991.08',
                periodLabel: '12/2026',
                branchName: 'Hanoi Cau Giay Hub',
                onPlatformRevenue: Money.vnd(22400000),
                offPlatformRevenue: Money.vnd(4000000),
                platformCommission: Money.vnd(1344000),
                withholdingTaxNd117: Money.vnd(2240000),
                operatingCosts: Money.vnd(2900000),
                netProfit: Money.vnd(19916000),
                utilizationPercent: 83.3,
                bookedDays: 25,
                availableDays: 30,
                tripsCount: 9,
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Large Text 1.35x · Light',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const OwnerPnlDashboardCard(
                vehicleTitle: 'Kia Carnival Signature',
                licensePlate: '51K-704.55',
                periodLabel: '12/2026',
                onPlatformRevenue: Money.vnd(31000000),
                offPlatformRevenue: Money.vnd(5000000),
                platformCommission: Money.vnd(1860000),
                withholdingTaxNd117: Money.vnd(3100000),
                operatingCosts: Money.vnd(4500000),
                netProfit: Money.vnd(26540000),
                utilizationPercent: 80.0,
                bookedDays: 24,
                availableDays: 30,
                tripsCount: 6,
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V1.5 OwnerGpsTrackingCard giám sát an ninh GPS (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v15_owner_gps_tracking_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · L0 Coarse 15m Privacy · Light',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              child: const OwnerGpsTrackingCard(
                vehicleTitle: 'Mitsubishi Xpander AT',
                licensePlate: '51K-882.19',
                gpsDeviceId: 'GPS4G-SGN-001',
                alertLevel: SecurityAlertLevel.l0,
                theftRiskScore: 12,
                refreshMode: TrackingRefreshMode.coarseP2pInterval,
                coarseRefreshMinutes: 15,
                zoneLabel: 'Quận 7, TP.HCM',
                speedKmh: 38,
                batteryPercent: 94,
                lastUpdatedLabel: '13/12/2026 10:15 UTC+7',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · L3 Realtime Escalation · Dark',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.dark,
              child: const OwnerGpsTrackingCard(
                vehicleTitle: 'VinFast VF 8 Eco EV',
                licensePlate: '30K-991.08',
                gpsDeviceId: 'GPS4G-HAN-008',
                alertLevel: SecurityAlertLevel.l3,
                theftRiskScore: 84,
                refreshMode: TrackingRefreshMode.realtimeWebSocket,
                coarseRefreshMinutes: 0,
                zoneLabel: 'Near Border Corridor, Tay Ninh',
                speedKmh: 76,
                batteryPercent: 42,
                lastUpdatedLabel: '13/12/2026 10:42 UTC+7',
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · L4 Emergency · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.owner,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const OwnerGpsTrackingCard(
                vehicleTitle: 'Kia Carnival Signature',
                licensePlate: '51K-704.55',
                gpsDeviceId: 'GPS4G-SGN-014',
                alertLevel: SecurityAlertLevel.l4,
                theftRiskScore: 96,
                refreshMode: TrackingRefreshMode.realtimeWebSocket,
                coarseRefreshMinutes: 0,
                zoneLabel: 'Mất tín hiệu kèm tháo nguồn',
                speedKmh: 0,
                batteryPercent: 18,
                lastUpdatedLabel: '13/12/2026 10:45 UTC+7',
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V1.5 OfferChatCard & MicroClaimChatCard thẻ chat có cấu trúc (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v15_offer_and_micro_claim_chat_cards',
      builder: () {
        final sampleOffer = MakeOfferEntity(
          offerId: 'ofr_2026_01',
          bookingId: 'bk_v15_001',
          vehicleId: 'veh_hcmc_vf8_02',
          vehicleName: 'VinFast VF 8 Eco EV',
          startAtUtc: DateTime.utc(2026, 12, 14, 2),
          endAtUtc: DateTime.utc(2026, 12, 18, 2),
          rentalDays: 4,
          isWeekdayOnly: true,
          isHolidayOrPeak: false,
          listedDailyRate: const Money.vnd(1050000),
          proposedDailyRate: const Money.vnd(950000),
          status: OfferStatus.accepted,
          counterRound: 1,
          createdAtUtc: DateTime.utc(2026, 12, 13, 8),
          expiresAtUtc: DateTime.utc(2026, 12, 13, 12),
          regeneratedQuote: const RegeneratedOfferQuoteBreakdown(
            priceQuoteId: 'qt_offer_8821',
            rentalDays: 4,
            agreedDailyRate: Money.vnd(950000),
            rentalSubtotal: Money.vnd(3800000),
            renterServiceFee: Money.vnd(228000),
            tripInsuranceFee: Money.vnd(360000),
            totalCustomerPayable: Money.vnd(4388000),
          ),
        );

        final sampleMicroClaim = MicroClaimCaseEntity(
          claimId: 'mc_2026_01',
          bookingId: 'bk_v15_001',
          bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
          selectedItem: const MicroClaimReferenceItem(
            code: 'BUMPER_LIGHT_SCRATCH',
            labelVi: 'Trầy xước nhẹ cản nhựa (< 15cm)',
            labelEn: 'Minor plastic bumper scratch (< 15cm)',
            fixedPrice: Money.vnd(850000),
            descriptionVi: 'Đánh bóng / sơn dặm cản nhựa tiêu chuẩn.',
          ),
          exclusionFactorsChecked: const <MicroClaimExclusionFactor>{},
          step: MicroClaimStep.step1InstantReference,
          status: MicroClaimStatus.proposedStep1,
          depositOrPreAuthAvailable: const Money.vnd(9000000),
          maxCapApplied: const Money.vnd(2000000),
          garageHoldHours: 72,
          evidencePhotoSha256: 'a7ffc6f8bf1ed76651c14756a061d662',
          createdAtUtc: DateTime.utc(2026, 12, 18, 3),
        );

        return GoldenTestGroup(
          columns: 2,
          children: <Widget>[
            GoldenTestScenario(
              name: 'VI · Offer Accepted · Light',
              child: _themedBox(
                role: DrivoUiRole.renter,
                brightness: Brightness.light,
                child: OfferChatCard(
                  offer: sampleOffer,
                  viewerRole: UserRole.renter,
                ),
              ),
            ),
            GoldenTestScenario(
              name: 'EN · Micro-Claim Step 1 · Dark',
              child: _themedBox(
                role: DrivoUiRole.renter,
                brightness: Brightness.dark,
                child: MicroClaimChatCard(
                  claimCase: sampleMicroClaim,
                  viewerRole: UserRole.renter,
                  localeCode: 'en',
                  onConfirmStep1WithBiometric: () {},
                  onDeclineToStep2Hold72h: () {},
                ),
              ),
            ),
            GoldenTestScenario(
              name: 'VI · Micro-Claim Escalated · Large 1.35x',
              child: _themedBox(
                role: DrivoUiRole.owner,
                brightness: Brightness.light,
                textScale: 1.35,
                child: MicroClaimChatCard(
                  claimCase: MicroClaimCaseEntity(
                    claimId: 'mc_2026_02',
                    bookingId: 'bk_v15_002',
                    bookingStatusApi: 'SETTLEMENT_WINDOW_24H',
                    selectedItem: sampleMicroClaim.selectedItem,
                    exclusionFactorsChecked: const <MicroClaimExclusionFactor>{
                      MicroClaimExclusionFactor.adasSensorCameraRadarZone,
                    },
                    step: MicroClaimStep.step1InstantReference,
                    status: MicroClaimStatus.escalatedToInsuranceOrDispute,
                    depositOrPreAuthAvailable: const Money.vnd(15000000),
                    maxCapApplied: const Money.vnd(2000000),
                    garageHoldHours: 72,
                    evidencePhotoSha256: 'e3b0c44298fc1c149afbf4c8996fb924',
                    createdAtUtc: DateTime.utc(2026, 12, 18, 4),
                    escalationReasonVi: 'Chạm vùng cảm biến ADAS — chuyển thẳng Bảo hiểm / Dispute Center.',
                  ),
                  viewerRole: UserRole.owner,
                  onRouteToDisputeCenter: () {},
                ),
              ),
            ),
          ],
        );
      },
    );

    // === 4 NEW BILINGUAL V2.0 GOLDENS (Total = 12 Goldens) ===

    goldenTest(
      'V2.0 DigitalKeyTier2Card Chìa khóa số BLE & Trả xe tầng hầm (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v20_digital_key_tier2_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · BLE Unlocked · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: DigitalKeyTier2Card(
                bookingCode: 'BK-V20-101',
                vehicleTitle: 'VinFast VF 8 Eco EV',
                iotBoxId: 'IOT-T2-SGN-088',
                doorLocked: false,
                hasValidOfflineToken: true,
                within500mGeofence: true,
                batteryVolts: 12.6,
                unlockSlaPercent: 99.7,
                showActionButtons: true,
                onUnlockPressed: () {},
                onLockPressed: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Basement Offline Return · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: const DigitalKeyTier2Card(
                bookingCode: 'BK-V20-102',
                vehicleTitle: 'Mitsubishi Xpander AT',
                iotBoxId: 'IOT-T2-HAN-012',
                doorLocked: true,
                hasValidOfflineToken: true,
                within500mGeofence: true,
                batteryVolts: 12.4,
                unlockSlaPercent: 99.6,
                offlineReturnStatusLabel:
                    'Hardware-signed & saved to SQLite (awaiting WORM sync)',
                localeCode: 'en',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · L3 Fallback · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const DigitalKeyTier2Card(
                bookingCode: 'BK-V20-103',
                vehicleTitle: 'VinFast VF 6 Plus EV',
                iotBoxId: 'IOT-T2-DAD-007',
                doorLocked: true,
                hasValidOfflineToken: true,
                within500mGeofence: false,
                batteryVolts: 11.6,
                unlockSlaPercent: 99.5,
                activeFallbackLabel: 'Tầng 3: Hộp khóa vật lý khẩn cấp + Kỹ thuật viên SLA <= 5 phút',
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V2.0 ChauffeurEmptyLegCard Biển vàng NĐ 158 & Empty-Leg nguyên xe (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v20_chauffeur_empty_leg_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Whole-Vehicle Charter · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: ChauffeurEmptyLegCard(
                routeTitle: 'Vũng Tàu -> TP. Hồ Chí Minh',
                dropoffSubtitle: 'Đón nội thành Vũng Tàu · Trả Q.1 TP.HCM',
                vehicleTitle: 'Kia Carnival 7 chỗ Biển vàng',
                licensePlate: '51B-289.44',
                enterpriseName: 'HTX Vận tải Du lịch Sài Gòn Xanh',
                gpkdNumber: 'GPKD-VT-79012',
                contractBadgeCode: 'PH-HD-2026-882',
                driverName: 'Nguyễn Thành Đạt (Hạng D)',
                driverContinuousMinutes: 95,
                driverDailyMinutes: 260,
                outboundStandardFare: const Money.vnd(2200000),
                emptyLegCharterFare: const Money.vnd(1150000),
                matchMode: EmptyLegMatchMode.autoMatch,
                seatsCapacity: 7,
                departureWindowLabel: '14:00 · 15/12/2026',
                onBookCharter: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Manual Concierge Pilot · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: ChauffeurEmptyLegCard(
                routeTitle: 'Hoi An -> Da Nang Airport',
                dropoffSubtitle: 'Whole-vehicle charter return trip',
                vehicleTitle: 'Ford Transit Limousine 9-Seat',
                licensePlate: '43B-091.18',
                enterpriseName: 'Central Coast Transport JSC',
                gpkdNumber: 'GPKD-VT-48009',
                contractBadgeCode: 'PH-HD-2026-411',
                driverName: 'Tran Van Minh (Class D)',
                driverContinuousMinutes: 60,
                driverDailyMinutes: 180,
                outboundStandardFare: const Money.vnd(1800000),
                emptyLegCharterFare: const Money.vnd(990000),
                matchMode: EmptyLegMatchMode.manualConciergePilot,
                seatsCapacity: 9,
                departureWindowLabel: '16:30 · 15/12/2026',
                localeCode: 'en',
                onBookCharter: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Large Text 1.35x · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const ChauffeurEmptyLegCard(
                routeTitle: 'Nha Trang -> Sân bay Cam Ranh',
                dropoffSubtitle: 'Bao trọn xe hợp đồng biển vàng',
                vehicleTitle: 'Toyota Innova Cross Biển vàng',
                licensePlate: '79B-044.12',
                enterpriseName: 'Công ty VT Khánh Hòa Express',
                gpkdNumber: 'GPKD-VT-56015',
                contractBadgeCode: 'PH-HD-2026-510',
                driverName: 'Lê Hoàng Nam (Hạng D)',
                driverContinuousMinutes: 120,
                driverDailyMinutes: 300,
                outboundStandardFare: Money.vnd(950000),
                emptyLegCharterFare: Money.vnd(550000),
                matchMode: EmptyLegMatchMode.manualConciergePilot,
                seatsCapacity: 7,
                departureWindowLabel: '09:00 · 16/12/2026',
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V2.0 B2bDriverTripCard Tài xế Doanh nghiệp B2B VAT & Cost Center (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v20_b2b_driver_trip_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · B2B-Ready VAT · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: B2bDriverTripCard(
                bookingCode: 'B2B-2026-081',
                companyName: 'Công ty TNHH Công nghệ Sao Việt',
                companyTaxCode: '0316889900',
                costCenterCode: 'CC-SALES-HCM',
                costCenterName: 'Khối Kinh doanh Miền Nam',
                vehicleTitle: 'VinFast VF 8 Eco EV',
                licensePlate: '51K-902.18',
                vatReadinessTier: B2bVatReadinessTier.legalEntityFleet,
                tripStatus: B2bTripStatus.readyForHandover,
                scheduleLabel: '14/12 – 16/12/2026',
                pickupLocation: 'Quận 7, TP.HCM',
                corporateBilledAmount: const Money.vnd(3200000),
                personalExcessAmount: Money.zero,
                creditAvailableAmount: const Money.vnd(168000000),
                creditLimitAmount: const Money.vnd(200000000),
                personalKycVerified: true,
                hasTier2DigitalKey: true,
                handoverPointsCaptured: 16,
                onStartHandover: () {},
                onOpenDigitalKey: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Personal Excess Split · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: B2bDriverTripCard(
                bookingCode: 'B2B-2026-082',
                companyName: 'Apex Logistics Vietnam JSC',
                companyTaxCode: '0108991122',
                costCenterCode: 'CC-OPS-HAN',
                costCenterName: 'Northern Operations',
                vehicleTitle: 'Toyota Veloz Cross AT',
                licensePlate: '30K-771.22',
                vatReadinessTier: B2bVatReadinessTier.approvedResellerModel,
                tripStatus: B2bTripStatus.inTrip,
                scheduleLabel: '14/12 – 15/12/2026',
                pickupLocation: 'Cau Giay, Hanoi',
                corporateBilledAmount: const Money.vnd(2400000),
                personalExcessAmount: const Money.vnd(350000),
                creditAvailableAmount: const Money.vnd(92000000),
                creditLimitAmount: const Money.vnd(150000000),
                personalKycVerified: true,
                hasTier2DigitalKey: true,
                handoverPointsCaptured: 16,
                localeCode: 'en',
                onStartHandover: () {},
                onOpenDigitalKey: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Large Text 1.35x · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: const B2bDriverTripCard(
                bookingCode: 'B2B-2026-083',
                companyName: 'Tập đoàn Năng lượng Xanh',
                companyTaxCode: '0401992233',
                costCenterCode: 'CC-ENG-DAD',
                costCenterName: 'Kỹ thuật Miền Trung',
                vehicleTitle: 'VinFast VF 6 Plus EV',
                licensePlate: '43K-552.01',
                vatReadinessTier: B2bVatReadinessTier.householdBusinessVat,
                tripStatus: B2bTripStatus.awaitingDriverKyc,
                scheduleLabel: '17/12/2026',
                pickupLocation: 'Hải Châu, Đà Nẵng',
                corporateBilledAmount: Money.vnd(1450000),
                personalExcessAmount: Money.zero,
                creditAvailableAmount: Money.vnd(80000000),
                creditLimitAmount: Money.vnd(100000000),
                personalKycVerified: false,
                hasTier2DigitalKey: true,
                handoverPointsCaptured: 0,
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'V2.0 PassportKycCard Hộ chiếu ICAO 9303 NFC & IDP BR-01 (vi/en · sáng/tối · cỡ chữ lớn)',
      fileName: 'v20_passport_kyc_card',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: <Widget>[
          GoldenTestScenario(
            name: 'VI · Vienna 1968 Approved · Light',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              child: PassportKycCard(
                passportMaskedNumber: 'P8***014',
                nationalityIso3: 'FRA',
                fullName: 'CLAIRE MARIE LAURENT',
                passiveAuthPassed: true,
                livenessScore: 0.97,
                licenseType: InternationalLicenseType.vienna1968Idp,
                selfDriveEligible: true,
                legalExplanation: 'IDP Công ước Vienna 1968 kèm bằng lái gốc còn hạn hợp lệ tại Việt Nam — mở khóa đặt ô tô tự lái.',
                onContinueSelfDrivePressed: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'EN · Geneva 1949 Locked + Chauffeur CTA · Dark',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.dark,
              child: PassportKycCard(
                passportMaskedNumber: '54***902',
                nationalityIso3: 'USA',
                fullName: 'ALEXANDER JAMES MORGAN',
                passiveAuthPassed: true,
                livenessScore: 0.96,
                licenseType: InternationalLicenseType.geneva1949Idp,
                selfDriveEligible: false,
                legalExplanation: 'Vietnam traffic law does not recognize Geneva 1949 IDP for self-drive. Self-drive is locked — book our licensed Chauffeur Service instead.',
                localeCode: 'en',
                onBookChauffeurPressed: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'VI · Geneva 1949 Locked · Large Text 1.35x',
            child: _themedBox(
              role: DrivoUiRole.renter,
              brightness: Brightness.light,
              textScale: 1.35,
              child: PassportKycCard(
                passportMaskedNumber: 'TZ***771',
                nationalityIso3: 'JPN',
                fullName: 'KENJI TAKAHASHI',
                passiveAuthPassed: true,
                livenessScore: 0.95,
                licenseType: InternationalLicenseType.geneva1949Idp,
                selfDriveEligible: false,
                legalExplanation: 'IDP Công ước Geneva 1949 không hợp lệ để tự lái tại Việt Nam. Hệ thống khóa tự lái và gợi ý đặt Xe có tài xế biển vàng.',
                onBookChauffeurPressed: () {},
              ),
            ),
          ),
        ],
      ),
    );
  });
}
