import 'package:drivo_app/features/b2b_driver/domain/b2b_driver_entities.dart';
import 'package:drivo_app/features/b2b_driver/domain/b2b_driver_usecases.dart';
import 'package:drivo_app/features/chauffeur/domain/chauffeur_entities.dart';
import 'package:drivo_app/features/chauffeur/domain/chauffeur_usecases.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/pricing/domain/pricing_entities.dart';
import 'package:drivo_app/features/owner/pricing/domain/pricing_usecases.dart';
import 'package:drivo_app/features/owner/team/domain/fleet_team_role.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_entities.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_usecases.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final nowUtc = DateTime.utc(2026, 12, 13, 10);

  group(
    'WS 3 — ND 158/2024 Yellow-Plate Chauffeur, Empty-Leg & RFQ Domain',
    () {
      const policy = ChauffeurPolicyConfig(
        maxContinuousDrivingHours: 4,
        maxDailyDrivingHours: 10,
        minCarSeats: 4,
        maxCarSeats: 45,
        rfqDefaultBidTtlMinutes: 180,
        platformServiceFeeRate: 0.12,
        supportedCityCodes: <String>['SGN', 'HAN', 'DAD', 'CXR', 'PQC'],
        defaultEmptyLegMatchMode: EmptyLegMatchMode.manualConciergePilot,
      );

      final validEnterprise = TransportEnterprise(
        id: 'ent-1',
        companyName: 'Vận tải Biển Vàng Sài Gòn',
        gpkdNumber: 'GPKD-VT-79-2025-001',
        gpkdExpiryUtc: nowUtc.add(const Duration(days: 200)),
        taxCode: '0316889912',
        verified: true,
      );

      YellowPlateVehicle buildVehicle({
        int seatClass = 7,
        TransportPlateColor plateColor = TransportPlateColor.yellow,
        TransportEnterprise? enterprise,
        String badgeCode = 'PH-HD-79-8821',
        DateTime? badgeExpiry,
        DateTime? inspectionExpiry,
        DateTime? insuranceExpiry,
      }) {
        return YellowPlateVehicle(
          id: 'veh-yp-1',
          enterprise: enterprise ?? validEnterprise,
          vehicleTitle: 'Kia Carnival 7 chỗ',
          seatClass: seatClass,
          licensePlate: plateColor.isCommercialYellow
              ? '51B-238.91'
              : '51K-882.19',
          plateColor: plateColor,
          contractBadgeCode: badgeCode,
          contractBadgeExpiryUtc:
              badgeExpiry ?? nowUtc.add(const Duration(days: 120)),
          commercialInspectionExpiryUtc:
              inspectionExpiry ?? nowUtc.add(const Duration(days: 120)),
          passengerInsuranceExpiryUtc:
              insuranceExpiry ?? nowUtc.add(const Duration(days: 120)),
          cityCode: 'SGN',
          allInTripRate: const Money.vnd(2400000),
          kmIncluded: 120,
          overtimeHourlyRate: const Money.vnd(180000),
        );
      }

      ChauffeurDriverProfile buildDriver({
        int continuousMinutes = 60,
        int dailyMinutes = 180,
      }) {
        return ChauffeurDriverProfile(
          id: 'drv-1',
          fullName: 'Nguyễn Thành Công',
          licenseClass: 'D',
          maskedPhone: '090***4418',
          rating: 4.95,
          completedTrips: 400,
          continuousDrivingMinutes: continuousMinutes,
          dailyDrivingMinutes: dailyMinutes,
          lastRestEndedAtUtc: nowUtc.subtract(
            Duration(minutes: continuousMinutes),
          ),
        );
      }

      const validManifest = <PassengerManifestEntry>[
        PassengerManifestEntry(
          id: 'p1',
          fullName: 'Nguyễn Minh Quân',
          idDocumentMasked: '0790***8912',
          phoneMasked: '090***1122',
          isLeadPassenger: true,
        ),
      ];

      test(
        'ValidateYellowPlateComplianceUseCase enforces ND 158/2024 strictly',
        () {
          const validator = ValidateYellowPlateComplianceUseCase();

          expect(
            validator(
              vehicle: buildVehicle(),
              policy: policy,
              nowUtc: nowUtc,
            ).isSuccess,
            isTrue,
          );

          // Blocks motorbike (2 seats)
          final motorbike = validator(
            vehicle: buildVehicle(seatClass: 2),
            policy: policy,
            nowUtc: nowUtc,
          );
          expect(
            (motorbike as FailureResult<void>).error.code,
            'NON_CAR_VEHICLE_FORBIDDEN',
          );

          // Blocks white private plate
          final whitePlate = validator(
            vehicle: buildVehicle(plateColor: TransportPlateColor.white),
            policy: policy,
            nowUtc: nowUtc,
          );
          expect(
            (whitePlate as FailureResult<void>).error.code,
            'YELLOW_PLATE_REQUIRED_ND158',
          );

          // Blocks expired GPKD
          final expiredGpkd = validator(
            vehicle: buildVehicle(
              enterprise: TransportEnterprise(
                id: 'ent-exp',
                companyName: 'Expired Co',
                gpkdNumber: 'GPKD-EXP',
                gpkdExpiryUtc: nowUtc.subtract(const Duration(days: 1)),
                taxCode: '0311111111',
                verified: true,
              ),
            ),
            policy: policy,
            nowUtc: nowUtc,
          );
          expect(
            (expiredGpkd as FailureResult<void>).error.code,
            'TRANSPORT_GPKD_INVALID_OR_EXPIRED',
          );

          // Blocks expired contract badge, inspection, insurance
          expect(
            (validator(
              vehicle: buildVehicle(
                badgeExpiry: nowUtc.subtract(const Duration(hours: 1)),
              ),
              policy: policy,
              nowUtc: nowUtc,
            ) as FailureResult<void>).error.code,
            'CONTRACT_BADGE_EXPIRED',
          );
          expect(
            (validator(
              vehicle: buildVehicle(
                inspectionExpiry: nowUtc.subtract(const Duration(hours: 1)),
              ),
              policy: policy,
              nowUtc: nowUtc,
            ) as FailureResult<void>).error.code,
            'COMMERCIAL_INSPECTION_EXPIRED',
          );
          expect(
            (validator(
              vehicle: buildVehicle(
                insuranceExpiry: nowUtc.subtract(const Duration(hours: 1)),
              ),
              policy: policy,
              nowUtc: nowUtc,
            ) as FailureResult<void>).error.code,
            'PASSENGER_INSURANCE_EXPIRED',
          );

          expect(
            TransportPlateColor.fromApiValue('yellow'),
            TransportPlateColor.yellow,
          );
          expect(
            TransportPlateColor.fromApiValue('WHITE'),
            TransportPlateColor.white,
          );
        },
      );

      test('EvaluateDriverHoursComplianceUseCase enforces 4h continuous and 10h daily law', () {
        const evaluator = EvaluateDriverHoursComplianceUseCase();

        final ok = evaluator(
          driver: buildDriver(continuousMinutes: 90, dailyMinutes: 240),
          policy: policy,
          plannedTripMinutes: 120,
        );
        expect(ok.isSuccess, isTrue);
        final report = (ok as Success<DrivingHoursComplianceReport>).value;
        expect(report.remainingContinuousMinutes, 150);
        expect(report.remainingDailyMinutes, 360);

        // Projected continuous > 240m -> blocked
        final over4h = evaluator(
          driver: buildDriver(continuousMinutes: 200, dailyMinutes: 250),
          policy: policy,
          plannedTripMinutes: 60,
        );
        expect(
          (over4h as FailureResult<DrivingHoursComplianceReport>).error.code,
          'DRIVER_CONTINUOUS_4H_LIMIT_EXCEEDED',
        );

        // Projected daily > 600m -> blocked
        final over10h = evaluator(
          driver: buildDriver(continuousMinutes: 60, dailyMinutes: 560),
          policy: policy,
          plannedTripMinutes: 60,
        );
        expect(
          (over10h as FailureResult<DrivingHoursComplianceReport>).error.code,
          'DRIVER_DAILY_10H_LIMIT_EXCEEDED',
        );
      });

      test('ValidatePassengerManifestUseCase & BuildElectronicTransportContractUseCase', () {
        const manifestValidator = ValidatePassengerManifestUseCase();
        const contractBuilder = BuildElectronicTransportContractUseCase();

        expect(
          (manifestValidator(
            passengers: const [],
            vehicleSeatClass: 7,
          ) as FailureResult<void>).error.code,
          'PASSENGER_MANIFEST_REQUIRED',
        );
        expect(
          (manifestValidator(
            passengers: List<PassengerManifestEntry>.generate(
              7,
              (i) => PassengerManifestEntry(
                id: 'p$i',
                fullName: 'Khách $i',
                idDocumentMasked: '0790***000$i',
                phoneMasked: '090***000$i',
              ),
            ),
            vehicleSeatClass: 7,
          ) as FailureResult<void>).error.code,
          'PASSENGER_COUNT_EXCEEDS_CAPACITY',
        );
        expect(
          (manifestValidator(
            passengers: const <PassengerManifestEntry>[
              PassengerManifestEntry(
                id: 'p1',
                fullName: 'A',
                idDocumentMasked: '0790***1111',
                phoneMasked: '090***1111',
              ),
            ],
            vehicleSeatClass: 7,
          ) as FailureResult<void>).error.code,
          'PASSENGER_NAME_INVALID',
        );
        expect(
          (manifestValidator(
            passengers: const <PassengerManifestEntry>[
              PassengerManifestEntry(
                id: 'p1',
                fullName: 'Nguyễn Văn A',
                idDocumentMasked: '12',
                phoneMasked: '090***1111',
              ),
            ],
            vehicleSeatClass: 7,
          ) as FailureResult<void>).error.code,
          'PASSENGER_DOCUMENT_REQUIRED',
        );
        expect(
          manifestValidator(
            passengers: validManifest,
            vehicleSeatClass: 7,
          ).isSuccess,
          isTrue,
        );

        final contract = contractBuilder(
          bookingId: 'bk-99',
          vehicle: buildVehicle(),
          driver: buildDriver(),
          pickupAddress: 'Tân Sơn Nhất',
          dropoffAddress: 'Quận 1',
          passengers: validManifest,
          allInTotal: const Money.vnd(2400000),
          generatedAtUtc: nowUtc,
        );
        expect(contract.clausesVi.length, 4);
        expect(contract.clausesEn.length, 4);
        expect(contract.contractCode, startsWith('HDVC-2026-'));
      });

      test('ValidateEmptyLegBookingUseCase strictly enforces WHOLE_VEHICLE_CHARTER_ONLY', () {
        const validator = ValidateEmptyLegBookingUseCase();
        final deal = EmptyLegDeal(
          id: 'el-1',
          vehicle: buildVehicle(),
          driver: buildDriver(),
          originCityCode: 'SGN',
          originCityLabelVi: 'Vũng Tàu → TP.HCM',
          originCityLabelEn: 'Vung Tau → HCMC',
          destinationCityCode: 'SGN',
          destinationCityLabelVi: 'Quận 1',
          destinationCityLabelEn: 'District 1',
          departureWindowStartUtc: nowUtc.add(const Duration(hours: 2)),
          departureWindowEndUtc: nowUtc.add(const Duration(hours: 4)),
          outboundStandardFare: const Money.vnd(2600000),
          emptyLegCharterFare: const Money.vnd(1300000),
          matchMode: EmptyLegMatchMode.manualConciergePilot,
          opsApproved: true,
        );

        expect(deal.discountPercent, 50);
        expect(deal.savingsAmount, const Money.vnd(1300000));

        // Single-seat requested -> strictly blocked!
        final singleSeatBlocked = validator(
          deal: deal,
          requestedMode: EmptyLegBookingMode.wholeVehicleCharterOnly,
          requestedSingleSeat: true,
          passengers: validManifest,
          policy: policy,
          nowUtc: nowUtc,
        );
        expect(
          (singleSeatBlocked as FailureResult<void>).error.code,
          'EMPTY_LEG_SINGLE_SEAT_FORBIDDEN',
        );

        // Pooled mode requested -> strictly blocked!
        final pooledBlocked = validator(
          deal: deal,
          requestedMode: EmptyLegBookingMode.singleSeatPooledForbidden,
          requestedSingleSeat: false,
          passengers: validManifest,
          policy: policy,
          nowUtc: nowUtc,
        );
        expect(
          (pooledBlocked as FailureResult<void>).error.code,
          'EMPTY_LEG_SINGLE_SEAT_FORBIDDEN',
        );

        // Unapproved pilot -> blocked
        final unapproved = validator(
          deal: deal.copyWith(opsApproved: false),
          requestedMode: EmptyLegBookingMode.wholeVehicleCharterOnly,
          requestedSingleSeat: false,
          passengers: validManifest,
          policy: policy,
          nowUtc: nowUtc,
        );
        expect(
          (unapproved as FailureResult<void>).error.code,
          'EMPTY_LEG_OPS_APPROVAL_PENDING',
        );

        // Reserved -> blocked
        final reserved = validator(
          deal: deal.copyWith(reserved: true),
          requestedMode: EmptyLegBookingMode.wholeVehicleCharterOnly,
          requestedSingleSeat: false,
          passengers: validManifest,
          policy: policy,
          nowUtc: nowUtc,
        );
        expect(
          (reserved as FailureResult<void>).error.code,
          'EMPTY_LEG_ALREADY_RESERVED',
        );

        // Valid whole-vehicle charter -> passes!
        expect(
          validator(
            deal: deal,
            requestedMode: EmptyLegBookingMode.wholeVehicleCharterOnly,
            requestedSingleSeat: false,
            passengers: validManifest,
            policy: policy,
            nowUtc: nowUtc,
          ).isSuccess,
          isTrue,
        );
      });

      test('ValidateRfqSubmissionUseCase, ValidateRfqBidSelectionUseCase & ValidateDriverDispatchTransitionUseCase', () {
        const rfqSubmit = ValidateRfqSubmissionUseCase();
        const rfqBidSelect = ValidateRfqBidSelectionUseCase();
        const dispatchValidator = ValidateDriverDispatchTransitionUseCase();

        // Invalid city / stops / seat class
        expect(
          (rfqSubmit(
            title: 'Đoàn sự kiện',
            cityCode: 'XXX',
            stops: const <String>['A', 'B'],
            eventStartAtUtc: nowUtc.add(const Duration(days: 2)),
            eventEndAtUtc: nowUtc.add(const Duration(days: 2, hours: 6)),
            passengerCount: 4,
            requestedSeatClass: 7,
            policy: policy,
            nowUtc: nowUtc,
          ) as FailureResult<void>).error.code,
          'RFQ_CITY_UNSUPPORTED',
        );
        expect(
          (rfqSubmit(
            title: 'Đoàn sự kiện',
            cityCode: 'DAD',
            stops: const <String>['Chỉ 1 điểm'],
            eventStartAtUtc: nowUtc.add(const Duration(days: 2)),
            eventEndAtUtc: nowUtc.add(const Duration(days: 2, hours: 6)),
            passengerCount: 4,
            requestedSeatClass: 7,
            policy: policy,
            nowUtc: nowUtc,
          ) as FailureResult<void>).error.code,
          'RFQ_MIN_TWO_STOPS_REQUIRED',
        );
        expect(
          rfqSubmit(
            title: 'Hội nghị khách hàng Đà Nẵng',
            cityCode: 'DAD',
            stops: const <String>[
              'Sân bay DAD',
              'Furama Resort',
              'Bà Nà Hills',
            ],
            eventStartAtUtc: nowUtc.add(const Duration(days: 2)),
            eventEndAtUtc: nowUtc.add(const Duration(days: 2, hours: 8)),
            passengerCount: 6,
            requestedSeatClass: 7,
            policy: policy,
            nowUtc: nowUtc,
          ).isSuccess,
          isTrue,
        );

        final activeBid = RfqBid(
          id: 'bid-1',
          rfqId: 'rfq-1',
          vehicle: buildVehicle(),
          driver: buildDriver(),
          allInQuote: const Money.vnd(4000000),
          inclusionsSummaryVi: 'All-in',
          inclusionsSummaryEn: 'All-in',
          expiresAtUtc: nowUtc.add(const Duration(hours: 2)),
        );
        final expiredBid = RfqBid(
          id: 'bid-exp',
          rfqId: 'rfq-1',
          vehicle: buildVehicle(),
          driver: buildDriver(),
          allInQuote: const Money.vnd(3800000),
          inclusionsSummaryVi: 'All-in',
          inclusionsSummaryEn: 'All-in',
          expiresAtUtc: nowUtc.subtract(const Duration(minutes: 5)),
        );
        final rfq = RfqRequest(
          id: 'rfq-1',
          eventType: RfqEventType.wedding,
          title: 'Xe cưới',
          cityCode: 'SGN',
          stops: const <String>['A', 'B'],
          eventStartAtUtc: nowUtc.add(const Duration(days: 2)),
          eventEndAtUtc: nowUtc.add(const Duration(days: 2, hours: 8)),
          passengerCount: 5,
          requestedSeatClass: 7,
          notes: '',
          status: RfqStatus.openForBids,
          bids: <RfqBid>[activeBid, expiredBid],
          createdAtUtc: nowUtc,
        );

        expect(
          (rfqBidSelect(
            rfq: rfq,
            bid: expiredBid,
            policy: policy,
            nowUtc: nowUtc,
          ) as FailureResult<void>).error.code,
          'RFQ_BID_TTL_EXPIRED',
        );
        expect(
          rfqBidSelect(
            rfq: rfq,
            bid: activeBid,
            policy: policy,
            nowUtc: nowUtc,
          ).isSuccess,
          isTrue,
        );

        // Driver dispatch transition checks
        final order = DriverDispatchOrder(
          dispatchId: 'dsp-1',
          bookingId: 'bk-1',
          bookingCode: 'CHF-1',
          serviceLabelVi: 'Sân bay',
          serviceLabelEn: 'Airport',
          pickupAddress: 'TSN',
          dropoffAddress: 'Q1',
          pickupAtUtc: nowUtc.add(const Duration(hours: 1)),
          estimatedTripMinutes: 60,
          passengerCount: 3,
          vehicle: buildVehicle(),
          driver: buildDriver(continuousMinutes: 210, dailyMinutes: 300),
          status: DriverDispatchStatus.assigned,
        );

        // Jump assigned -> completed blocked
        expect(
          (dispatchValidator(
            order: order,
            nextStatus: DriverDispatchStatus.completed,
            policy: policy,
            nowUtc: nowUtc,
          ) as FailureResult<DriverDispatchStatus>).error.code,
          'DISPATCH_INVALID_TRANSITION',
        );

        // 210 + 60 = 270 > 240 -> blocked!
        expect(
          (dispatchValidator(
            order: order,
            nextStatus: DriverDispatchStatus.accepted,
            policy: policy,
            nowUtc: nowUtc,
          ) as FailureResult<DriverDispatchStatus>).error.code,
          'DRIVER_CONTINUOUS_4H_LIMIT_EXCEEDED',
        );

        // Compliant driver -> passes!
        expect(
          dispatchValidator(
            order: order.copyWith(driver: buildDriver(continuousMinutes: 60)),
            nextStatus: DriverDispatchStatus.accepted,
            policy: policy,
            nowUtc: nowUtc,
          ).isSuccess,
          isTrue,
        );
      });
    },
  );

  group('WS 4 — Authorized Corporate Driver B2B Domain (BR-01 & VAT)', () {
    const policy = B2bDriverPolicyConfig(
      minHandoverPoints: 16,
      creditWarningUtilizationRatio: 0.80,
      vatReadyRequiredForCorporateBilling: true,
      invitationValidityHours: 72,
    );

    final pendingInvite = CorporateDriverInvitation(
      invitationId: 'inv-1',
      corporateAccountId: 'corp-1',
      companyName: 'Công ty Hoàng Long',
      companyTaxCode: '0315228899',
      invitedByAdminName: 'Admin Hà',
      costCenterCode: 'CC-SALES-SGN',
      costCenterName: 'Kinh doanh',
      employeeRole: 'AUTHORIZED_EMPLOYEE',
      invitedAtUtc: nowUtc.subtract(const Duration(hours: 2)),
      expiresAtUtc: nowUtc.add(const Duration(hours: 48)),
      status: B2bInvitationStatus.pending,
    );

    final verifiedKyc = PersonalDriverKycState(
      driverFullName: 'Nguyễn Minh Quân',
      maskedCccd: '0790***8912',
      nfcCccdVerified: true,
      livenessVerified: true,
      gplxVerified: true,
      gplxClass: 'B2',
      status: PersonalKycStatus.verified,
      gplxExpiryUtc: nowUtc.add(const Duration(days: 365)),
      verifiedAtUtc: nowUtc,
    );

    const healthyCredit = CorporateCreditSummary(
      corporateAccountId: 'corp-1',
      companyName: 'Công ty Hoàng Long',
      companyTaxCode: '0315228899',
      creditLimit: Money.vnd(200000000),
      usedPostpaidBalance: Money.vnd(80000000),
      statementCycleLabelVi: 'Sao kê tháng',
      statementCycleLabelEn: 'Monthly Statement',
    );

    final b2bTrip = B2bAssignedTrip(
      bookingId: 'bk-b2b-1',
      bookingCode: 'B2B-101',
      corporateAccountId: 'corp-1',
      companyName: 'Công ty Hoàng Long',
      companyTaxCode: '0315228899',
      costCenterCode: 'CC-SALES-SGN',
      costCenterName: 'Kinh doanh',
      vehicleId: 'veh-1',
      vehicleTitle: 'VinFast VF 8',
      licensePlate: '51K-882.19',
      isB2bVatReady: true,
      vatReadinessTier: B2bVatReadinessTier.legalEntityFleet,
      startAtUtc: nowUtc.add(const Duration(hours: 2)),
      endAtUtc: nowUtc.add(const Duration(days: 2)),
      pickupLocation: 'Quận 1',
      corporateBilledAmount: const Money.vnd(3200000),
      personalExcessAmount: const Money.vnd(150000),
      hasTier2DigitalKey: true,
      handoverPointsCaptured: 16,
      handoverCheckInCompleted: false,
      handoverCheckOutCompleted: false,
      status: B2bTripStatus.readyForHandover,
    );

    test('ValidateCorporateInvitationAcceptUseCase & ValidateB2bDriverBr01KycUseCase', () {
      const inviteValidator = ValidateCorporateInvitationAcceptUseCase();
      const kycValidator = ValidateB2bDriverBr01KycUseCase();

      expect(
        inviteValidator(invitation: pendingInvite, nowUtc: nowUtc).isSuccess,
        isTrue,
      );
      expect(
        (inviteValidator(
          invitation: pendingInvite.copyWith(
            status: B2bInvitationStatus.accepted,
          ),
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_INVITATION_NOT_PENDING',
      );
      expect(
        (inviteValidator(
          invitation: pendingInvite,
          nowUtc: nowUtc.add(const Duration(days: 5)),
        ) as FailureResult<void>).error.code,
        'B2B_INVITATION_EXPIRED',
      );

      expect(
        (kycValidator(
          kyc: verifiedKyc.copyWith(nfcCccdVerified: false),
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_DRIVER_NFC_CCCD_REQUIRED',
      );
      expect(
        (kycValidator(
          kyc: verifiedKyc.copyWith(livenessVerified: false),
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_DRIVER_LIVENESS_REQUIRED',
      );
      expect(
        (kycValidator(
          kyc: verifiedKyc.copyWith(
            gplxExpiryUtc: nowUtc.subtract(const Duration(days: 1)),
          ),
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_DRIVER_GPLX_INVALID',
      );
      expect(kycValidator(kyc: verifiedKyc, nowUtc: nowUtc).isSuccess, isTrue);
    });

    test('ValidateB2bTripHandoverEligibilityUseCase & CalculateB2bExpenseSplitUseCase', () {
      const handoverValidator = ValidateB2bTripHandoverEligibilityUseCase();
      const splitCalc = CalculateB2bExpenseSplitUseCase();

      // Credit over limit -> blocked
      const overLimitCredit = CorporateCreditSummary(
        corporateAccountId: 'corp-1',
        companyName: 'Công ty Hoàng Long',
        companyTaxCode: '0315228899',
        creditLimit: Money.vnd(100000000),
        usedPostpaidBalance: Money.vnd(120000000),
        statementCycleLabelVi: 'Sao kê',
        statementCycleLabelEn: 'Statement',
      );
      expect(
        (handoverValidator(
          hasAcceptedCorporateInvite: true,
          personalKyc: verifiedKyc,
          creditSummary: overLimitCredit,
          trip: b2bTrip,
          policy: policy,
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_CORPORATE_CREDIT_LIMIT_EXCEEDED',
      );

      // Non-VAT vehicle -> blocked
      final nonVatTrip = B2bAssignedTrip(
        bookingId: 'bk-non-vat',
        bookingCode: 'B2B-102',
        corporateAccountId: 'corp-1',
        companyName: 'Công ty Hoàng Long',
        companyTaxCode: '0315228899',
        costCenterCode: 'CC-SALES-SGN',
        costCenterName: 'Kinh doanh',
        vehicleId: 'veh-2',
        vehicleTitle: 'Personal Car',
        licensePlate: '51G-111.22',
        isB2bVatReady: false,
        vatReadinessTier: B2bVatReadinessTier.notVatReady,
        startAtUtc: nowUtc,
        endAtUtc: nowUtc.add(const Duration(days: 1)),
        pickupLocation: 'Q1',
        corporateBilledAmount: const Money.vnd(1000000),
        personalExcessAmount: Money.zero,
        hasTier2DigitalKey: false,
        handoverPointsCaptured: 16,
        handoverCheckInCompleted: false,
        handoverCheckOutCompleted: false,
        status: B2bTripStatus.readyForHandover,
      );
      expect(
        (handoverValidator(
          hasAcceptedCorporateInvite: true,
          personalKyc: verifiedKyc,
          creditSummary: healthyCredit,
          trip: nonVatTrip,
          policy: policy,
          nowUtc: nowUtc,
        ) as FailureResult<void>).error.code,
        'B2B_VEHICLE_NOT_VAT_READY',
      );

      // Under 16 points -> blocked
      expect(
        (handoverValidator(
          hasAcceptedCorporateInvite: true,
          personalKyc: verifiedKyc,
          creditSummary: healthyCredit,
          trip: b2bTrip,
          policy: policy,
          nowUtc: nowUtc,
          capturedPointsForSubmit: 12,
        ) as FailureResult<void>).error.code,
        'HANDOVER_MIN_POINTS_NOT_MET',
      );

      // Valid -> passes!
      expect(
        handoverValidator(
          hasAcceptedCorporateInvite: true,
          personalKyc: verifiedKyc,
          creditSummary: healthyCredit,
          trip: b2bTrip,
          policy: policy,
          nowUtc: nowUtc,
          capturedPointsForSubmit: 16,
        ).isSuccess,
        isTrue,
      );

      final split = splitCalc(
        trip: b2bTrip,
        additionalPersonalExcess: const Money.vnd(100000),
      );
      expect(split.corporatePostpaidAmount, const Money.vnd(3200000));
      expect(split.personalExcessAmount, const Money.vnd(250000));
      expect(split.combinedTotal, const Money.vnd(3450000));
      expect(split.vatInvoiceIssuedToCompany, isTrue);
      expect(
        B2bVatReadinessTier.fromApiValue('HOUSEHOLD_BUSINESS_VAT'),
        B2bVatReadinessTier.householdBusinessVat,
      );
    });
  });

  group('WS 5 & WS 2 — Owner Dynamic Pricing & Dual-GPS SOC L4 Domain', () {
    const pricingPolicy = PricingPolicyConfig(
      minDailyRate: Money.vnd(400000),
      maxDailyRate: Money.vnd(10000000),
      weekendMaxMultiplier: 1.3,
      holidayMaxMultiplier: 1.8,
      kmLimitMinPerDay: 300,
      kmLimitMaxPerDay: 500,
      overKmRateCap: Money.vnd(5000),
      lateHourlyRateCap: Money.vnd(150000),
      cleaningFeeCap: Money.vnd(500000),
      lateGraceMinutes: 30,
      lateFullDayThresholdHours: 5,
      maxDeliveryFeePerKm: Money.vnd(20000),
    );

    test('EvaluateDynamicPricingSuggestionUseCase clamps strictly inside [min_floor, max_ceiling] and blocks FLEET_STAFF', () {
      const evaluator = EvaluateDynamicPricingSuggestionUseCase();
      final suggestion = DynamicPricingSuggestion(
        vehicleId: 'veh-1',
        cityCode: 'SGN',
        zoneLabel: 'Quận 1',
        holidayLabel: 'Cao điểm',
        marketOccupancyPercent: 86,
        demandMultiplier: 1.35,
        baseWeekdayRate: const Money.vnd(1300000),
        rawSuggestedDailyRate: const Money.vnd(1755000),
        clampedSuggestedDailyRate: const Money.vnd(1550000),
        projectedBookingUpliftPercent: 20,
        bounds: const DynamicPricingBounds(
          minFloorRate: Money.vnd(1100000),
          maxCeilingRate: Money.vnd(1550000),
        ),
        lockedActiveBookingsCount: 2,
        generatedAtUtc: nowUtc,
      );

      // FLEET_STAFF blocked
      expect(
        evaluator(
          suggestion: suggestion,
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetStaff,
        ).isFailure,
        isTrue,
      );

      // Inverted bounds blocked
      expect(
        (evaluator(
          suggestion: suggestion.copyWith(
            bounds: const DynamicPricingBounds(
              minFloorRate: Money.vnd(1600000),
              maxCeilingRate: Money.vnd(1200000),
            ),
          ),
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ) as FailureResult<DynamicPricingSuggestion>).error.code,
        'DYNAMIC_BOUNDS_INVERTED',
      );

      // Floor below platform min blocked
      expect(
        (evaluator(
          suggestion: suggestion.copyWith(
            bounds: const DynamicPricingBounds(
              minFloorRate: Money.vnd(200000),
              maxCeilingRate: Money.vnd(1500000),
            ),
          ),
          policy: pricingPolicy,
          actorRole: FleetMemberRole.fleetOwner,
        ) as FailureResult<DynamicPricingSuggestion>).error.code,
        'DYNAMIC_FLOOR_BELOW_PLATFORM_MIN',
      );

      // Clamps raw 1,755,000 down to maxCeiling 1,550,000
      final clamped = (evaluator(
        suggestion: suggestion,
        policy: pricingPolicy,
        actorRole: FleetMemberRole.fleetOwner,
      ) as Success<DynamicPricingSuggestion>).value;
      expect(clamped.rawSuggestedDailyRate, const Money.vnd(1755000));
      expect(clamped.clampedSuggestedDailyRate, const Money.vnd(1550000));
      expect(clamped.wasClampedToBounds, isTrue);
      expect(clamped.hasLockedBookings, isTrue);
    });

    test('CorrelateDualGpsHealthUseCase detects wire-cut, spoofing, jamming -> L4 <10m SLA & ZERO remote cut-off', () {
      const correlator = CorrelateDualGpsHealthUseCase();
      const socValidator = ValidateSocL4IncidentActionUseCase();
      const trackingPolicy = TrackingPolicyConfig(
        coarseRefreshMinMinutes: 15,
        coarseRefreshMaxMinutes: 30,
        defaultCoarseRefreshMinutes: 15,
        realtimeMinSeverityRank: 3,
        highRiskScoreThreshold: 70,
        socL4SlaTargetMinutes: 10,
      );

      final healthyPrimary = DualGpsDeviceTelemetry(
        deviceId: 'PRI-1',
        role: GpsTrackerRole.primaryWired,
        status: GpsDeviceHealthStatus.healthy,
        externalPowerConnected: true,
        accOn: true,
        batteryPercent: 95,
        lastHeartbeatAtUtc: nowUtc,
        movingDetected: true,
        speedKmh: 40,
      );
      final healthySecondary = DualGpsDeviceTelemetry(
        deviceId: 'SEC-1',
        role: GpsTrackerRole.secondaryHiddenBattery,
        status: GpsDeviceHealthStatus.healthy,
        externalPowerConnected: false,
        accOn: false,
        batteryPercent: 85,
        lastHeartbeatAtUtc: nowUtc,
        movingDetected: true,
        speedKmh: 40,
      );

      // Normal pair
      final normal = correlator(
        vehicleId: 'veh-1',
        primaryWired: healthyPrimary,
        secondaryHiddenBattery: healthySecondary,
        policy: trackingPolicy,
        nowUtc: nowUtc,
      );
      expect(normal.correlationVerdict, DualGpsCorrelationVerdict.normal);
      expect(normal.activeSocIncident, isNull);
      expect(normal.hiddenLocationExposedToRenter, isFalse);
      expect(normal.remoteEngineCutoffAllowed, isFalse);

      // Primary wire-cut -> L4 + SOC <10m SLA + hidden tracker woken
      final wireCut = correlator(
        vehicleId: 'veh-1',
        primaryWired: healthyPrimary.copyWith(
          externalPowerConnected: false,
          status: GpsDeviceHealthStatus.powerCut,
        ),
        secondaryHiddenBattery: healthySecondary,
        policy: trackingPolicy,
        nowUtc: nowUtc,
      );
      expect(
        wireCut.correlationVerdict,
        DualGpsCorrelationVerdict.primaryPowerCutTamperL4,
      );
      expect(wireCut.secondaryHiddenBattery.highFrequencyWakeActive, isTrue);
      expect(wireCut.activeSocIncident, isNotNull);
      expect(wireCut.activeSocIncident!.remoteEngineCutoffAllowed, isFalse);
      expect(
        wireCut.activeSocIncident!.isWithinSlaAt(
          nowUtc.add(const Duration(minutes: 4)),
        ),
        isTrue,
      );
      expect(
        wireCut.activeSocIncident!
            .remainingSlaAt(nowUtc.add(const Duration(minutes: 4)))
            .inMinutes,
        6,
      );

      // Spoofed stationary primary + moving hidden tracker -> L4
      final spoofed = correlator(
        vehicleId: 'veh-1',
        primaryWired: healthyPrimary.copyWith(
          movingDetected: false,
          speedKmh: 0,
        ),
        secondaryHiddenBattery: healthySecondary.copyWith(
          movingDetected: true,
          speedKmh: 55,
        ),
        policy: trackingPolicy,
        nowUtc: nowUtc,
      );
      expect(
        spoofed.correlationVerdict,
        DualGpsCorrelationVerdict.spoofedStationaryMismatchL4,
      );

      // Jamming -> L4
      final jammed = correlator(
        vehicleId: 'veh-1',
        primaryWired: healthyPrimary.copyWith(
          status: GpsDeviceHealthStatus.jammed,
        ),
        secondaryHiddenBattery: healthySecondary,
        policy: trackingPolicy,
        nowUtc: nowUtc,
      );
      expect(
        jammed.correlationVerdict,
        DualGpsCorrelationVerdict.gsmGpsJammingL4,
      );

      // Low secondary battery -> L1 (not L4)
      final lowBat = correlator(
        vehicleId: 'veh-1',
        primaryWired: healthyPrimary,
        secondaryHiddenBattery: healthySecondary.copyWith(batteryPercent: 18),
        policy: trackingPolicy,
        nowUtc: nowUtc,
      );
      expect(
        lowBat.correlationVerdict,
        DualGpsCorrelationVerdict.secondaryBatteryLowL1,
      );
      expect(lowBat.activeSocIncident, isNull);

      // SOC action validator checks
      expect(
        (socValidator(
          actorRole: FleetTeamRole.owner,
          incident: null,
        ) as FailureResult<void>).error.code,
        'SOC_L4_INCIDENT_NOT_ACTIVE',
      );
      expect(
        socValidator(
          actorRole: FleetTeamRole.owner,
          incident: wireCut.activeSocIncident,
        ).isSuccess,
        isTrue,
      );
    });
  });
}
