import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/features/b2b_driver/application/b2b_driver_controller.dart';
import 'package:drivo_app/features/b2b_driver/domain/b2b_driver_entities.dart';
import 'package:drivo_app/features/chauffeur/application/chauffeur_controller.dart';
import 'package:drivo_app/features/chauffeur/domain/chauffeur_entities.dart';
import 'package:drivo_app/features/owner/fleet/application/fleet_controller.dart';
import 'package:drivo_app/features/owner/fleet/domain/fleet_role.dart';
import 'package:drivo_app/features/owner/pricing/application/pricing_controller.dart';
import 'package:drivo_app/features/owner/pricing/domain/pricing_entities.dart';
import 'package:drivo_app/features/owner/tracking/application/tracking_controller.dart';
import 'package:drivo_app/features/owner/tracking/domain/tracking_entities.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WS 3 — Chauffeur, Empty-Leg, RFQ & Driver Dispatch Controllers', () {
    test('ChauffeurBookingController manages manifest, bilingual contract & TGTT booking', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(
        chauffeurBookingControllerProvider,
        (_, _) {},
      );
      addTearDown(sub.close);

      final ctrl = container.read(chauffeurBookingControllerProvider.notifier);
      await ctrl.loadOfferings();

      var state = container.read(chauffeurBookingControllerProvider);
      expect(state.offerings.length, greaterThanOrEqualTo(3));
      expect(state.contractPreview, isNotNull);

      ctrl.selectOffering(state.offerings[1].id);
      ctrl.updateRoute(
        pickupAddress: 'Nội Bài T2',
        dropoffAddress: 'Hoàn Kiếm, Hà Nội',
      );
      ctrl.addPassenger(
        fullName: 'Trần Thị Lan',
        idDocumentMasked: '0011***2233',
        phoneMasked: '091***3344',
      );
      state = container.read(chauffeurBookingControllerProvider);
      expect(state.passengers.length, 2);

      // Invalid passenger rejected
      ctrl.addPassenger(fullName: 'A', idDocumentMasked: '1', phoneMasked: '');
      expect(
        container.read(chauffeurBookingControllerProvider).errorMessage,
        isNotNull,
      );

      final hoursReport = ctrl.evaluateSelectedDriverHours();
      expect(hoursReport?.isCompliant, isTrue);

      final bookingRes = await ctrl.submitChauffeurBooking();
      expect(bookingRes.isSuccess, isTrue);
      final booking = (bookingRes as Success<ChauffeurBooking>).value;
      expect(booking.paymentChannel, 'TGTT_ESCROW');
      expect(booking.vehicle.plateColor, TransportPlateColor.yellow);

      // Remove all passengers -> blocks booking
      for (final p in List<PassengerManifestEntry>.from(
        container.read(chauffeurBookingControllerProvider).passengers,
      )) {
        ctrl.removePassenger(p.id);
      }
      final noManifestRes = await ctrl.submitChauffeurBooking();
      expect(noManifestRes.isFailure, isTrue);
    });

    test('EmptyLegController filters 5 provinces, blocks single-seat, and books whole-vehicle charter', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(emptyLegControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(emptyLegControllerProvider.notifier);
      await ctrl.loadDeals();

      final allDeals = container.read(emptyLegControllerProvider).deals;
      expect(allDeals.length, 5);

      await ctrl.loadDeals(cityCode: 'DAD');
      expect(container.read(emptyLegControllerProvider).deals.length, 1);

      await ctrl.loadDeals();
      final target = container.read(emptyLegControllerProvider).deals.first;
      const manifest = <PassengerManifestEntry>[
        PassengerManifestEntry(
          id: 'p1',
          fullName: 'Lê Minh Tuấn',
          idDocumentMasked: '0790***4411',
          phoneMasked: '090***5566',
        ),
      ];

      // Strictly block single-seat request!
      final singleSeat = await ctrl.bookWholeVehicleCharter(
        deal: target,
        passengers: manifest,
        requestedSingleSeat: true,
      );
      expect(
        (singleSeat as FailureResult<ChauffeurBooking>).error.code,
        'EMPTY_LEG_SINGLE_SEAT_FORBIDDEN',
      );

      // Valid whole-vehicle charter succeeds
      final charter = await ctrl.bookWholeVehicleCharter(
        deal: target,
        passengers: manifest,
      );
      expect(charter.isSuccess, isTrue);
      expect(
        container.read(emptyLegControllerProvider).deals.first.reserved,
        isTrue,
      );
    });

    test('RfqEventsController submits multi-stop RFQ and awards 1 competing bid to TGTT', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(rfqEventsControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(rfqEventsControllerProvider.notifier);
      await ctrl.loadRequests();
      expect(container.read(rfqEventsControllerProvider).requests, isNotEmpty);

      final start = DateTime.now().toUtc().add(const Duration(days: 4));
      final createRes = await ctrl.submitRfq(
        eventType: RfqEventType.corporateEvent,
        title: 'Đưa đón hội nghị khách hàng Phú Quốc',
        cityCode: 'PQC',
        stops: const <String>[
          'Sân bay Phú Quốc',
          'Vinpearl Convention Center',
          'Sunset Town',
        ],
        eventStartAtUtc: start,
        eventEndAtUtc: start.add(const Duration(hours: 10)),
        passengerCount: 6,
        requestedSeatClass: 7,
      );
      expect(createRes.isSuccess, isTrue);

      final created = (createRes as Success<RfqRequest>).value;
      final awardRes = await ctrl.selectBidToConvertTgtt(
        rfqId: created.id,
        bidId: created.bids.first.id,
      );
      expect(awardRes.isSuccess, isTrue);
      final awarded = (awardRes as Success<RfqRequest>).value;
      expect(awarded.status, RfqStatus.bidAwarded);
      expect(awarded.convertedBookingCode, startsWith('RFQ-TGTT-'));

      // Unknown RFQ / bid rejected
      expect(
        (await ctrl.selectBidToConvertTgtt(
          rfqId: 'unknown',
          bidId: 'unknown',
        )).isFailure,
        isTrue,
      );
    });

    test('ChauffeurDriverDispatchController enforces 4h/10h limit and runs Pickup -> Start -> Complete', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(
        chauffeurDriverDispatchControllerProvider,
        (_, _) {},
      );
      addTearDown(sub.close);

      final ctrl = container.read(
        chauffeurDriverDispatchControllerProvider.notifier,
      );
      await ctrl.loadOrders();

      final orders = container
          .read(chauffeurDriverDispatchControllerProvider)
          .orders;
      expect(orders.length, 2);

      // Second order has driver at 235m continuous + 120m trip > 240m -> BLOCKED!
      final blocked = await ctrl.advanceOrder(
        dispatchId: orders[1].dispatchId,
        nextStatus: DriverDispatchStatus.accepted,
      );
      expect(
        (blocked as FailureResult<DriverDispatchOrder>).error.code,
        'DRIVER_CONTINUOUS_4H_LIMIT_EXCEEDED',
      );

      // First order compliant -> Accept -> Pickup -> Start Trip -> Complete Trip!
      final firstId = orders.first.dispatchId;
      for (final next in const <DriverDispatchStatus>[
        DriverDispatchStatus.accepted,
        DriverDispatchStatus.arrivedPickup,
        DriverDispatchStatus.inTrip,
        DriverDispatchStatus.completed,
      ]) {
        final res = await ctrl.advanceOrder(
          dispatchId: firstId,
          nextStatus: next,
        );
        expect(res.isSuccess, isTrue);
        expect((res as Success<DriverDispatchOrder>).value.status, next);
      }
    });
  });

  group(
    'WS 4 — B2bDriverController (Invite -> BR-01 KYC -> Handover & Tier-2 Key)',
    () {
      test('enforces invitation & personal BR-01 KYC before handover and digital key handoff', () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final sub = container.listen(b2bDriverControllerProvider, (_, _) {});
        addTearDown(sub.close);

        final ctrl = container.read(b2bDriverControllerProvider.notifier);
        await ctrl.loadHub();

        final initial = container.read(b2bDriverControllerProvider);
        expect(initial.invitations.length, 1);
        expect(initial.assignedTrips.length, 2);
        final tripId = initial.assignedTrips.first.bookingId;

        // Handover blocked before invitation acceptance
        final blockedNoInvite = await ctrl.completeHandover(
          bookingId: tripId,
          isCheckOut: false,
          capturedPoints: 16,
        );
        expect(
          (blockedNoInvite as FailureResult<B2bAssignedTrip>).error.code,
          'B2B_INVITATION_ACCEPTANCE_REQUIRED',
        );

        // Accept corporate invitation
        final acceptRes = await ctrl.acceptInvitation(
          initial.invitations.first.invitationId,
        );
        expect(acceptRes.isSuccess, isTrue);

        // Digital key handoff still blocked before personal BR-01 KYC
        final blockedNoKyc = await ctrl.activateDigitalKeyHandoff(tripId);
        expect(
          (blockedNoKyc as FailureResult<B2bAssignedTrip>).error.code,
          'B2B_DRIVER_NFC_CCCD_REQUIRED',
        );

        // Invalid NFC token & expired GPLX rejected
        expect(
          (await ctrl.completePersonalKyc(
            nfcSessionToken: 'bad',
            gplxNumberMasked: '790***1111',
            gplxClass: 'B2',
            gplxExpiryUtc: DateTime.now().toUtc().add(
              const Duration(days: 365),
            ),
          )).isFailure,
          isTrue,
        );
        expect(
          (await ctrl.completePersonalKyc(
            nfcSessionToken: 'nfc_valid_token_01',
            gplxNumberMasked: '790***1111',
            gplxClass: 'B2',
            gplxExpiryUtc: DateTime.now().toUtc().subtract(
              const Duration(days: 1),
            ),
          )).isFailure,
          isTrue,
        );

        // Complete personal BR-01 KYC
        final kycRes = await ctrl.completePersonalKyc(
          nfcSessionToken: 'nfc_cccd_b2b_ok_2026',
          gplxNumberMasked: '790***4411',
          gplxClass: 'B2',
          gplxExpiryUtc: DateTime.now().toUtc().add(const Duration(days: 700)),
        );
        expect(kycRes.isSuccess, isTrue);

        // Check-in with < 16 points blocked
        final tooFewPts = await ctrl.completeHandover(
          bookingId: tripId,
          isCheckOut: false,
          capturedPoints: 10,
        );
        expect(
          (tooFewPts as FailureResult<B2bAssignedTrip>).error.code,
          'HANDOVER_MIN_POINTS_NOT_MET',
        );

        // Activate Tier-2 Digital Key + Check-in 16+ -> Check-out 16+
        final keyRes = await ctrl.activateDigitalKeyHandoff(tripId);
        expect(keyRes.isSuccess, isTrue);

        final checkInRes = await ctrl.completeHandover(
          bookingId: tripId,
          isCheckOut: false,
          capturedPoints: 16,
        );
        expect(checkInRes.isSuccess, isTrue);
        expect(
          (checkInRes as Success<B2bAssignedTrip>).value.status,
          B2bTripStatus.inTrip,
        );

        final checkOutRes = await ctrl.completeHandover(
          bookingId: tripId,
          isCheckOut: true,
          capturedPoints: 18,
        );
        expect(checkOutRes.isSuccess, isTrue);
        expect(
          (checkOutRes as Success<B2bAssignedTrip>).value.status,
          B2bTripStatus.completed,
        );

        // Expense split cleanly separates corporate VAT vs personal excess
        final secondTrip = container
            .read(b2bDriverControllerProvider)
            .assignedTrips[1];
        final split = ctrl.computeExpenseSplit(secondTrip);
        expect(split.corporatePostpaidAmount, const Money.vnd(3850000));
        expect(split.personalExcessAmount, const Money.vnd(250000));
        expect(split.vatInvoiceIssuedToCompany, isTrue);
      });
    },
  );

  group('WS 5 & WS 2 — OwnerPricingController & OwnerTrackingController V2.0', () {
    test('OwnerPricingController applies clamped dynamic pricing suggestion & respects flag/RBAC', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerPricingControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(ownerPricingControllerProvider.notifier);
      await ctrl.loadPricing();

      final initial = container.read(ownerPricingControllerProvider);
      expect(initial.dynamicPricingEnabled, isTrue);
      expect(initial.selectedDynamicSuggestion, isNotNull);

      // Toggle auto-adjust with valid bounds
      final boundsRes = await ctrl.updateDynamicPricingBounds(
        minFloorRate: const Money.vnd(1150000),
        maxCeilingRate: const Money.vnd(1500000),
        autoAdjustEnabled: true,
      );
      expect(boundsRes.isSuccess, isTrue);
      expect(
        (boundsRes as Success<DynamicPricingSuggestion>)
            .value
            .clampedSuggestedDailyRate,
        const Money.vnd(1500000),
      );

      // Apply 1-tap clamped suggestion
      final applyRes = await ctrl.applySelectedDynamicSuggestion();
      expect(applyRes.isSuccess, isTrue);
      expect(
        container
            .read(ownerPricingControllerProvider)
            .selectedProfile
            ?.preset
            .weekdayRate,
        const Money.vnd(1500000),
      );

      // Disable flag -> blocks applying
      container
          .read(featureFlagsProvider.notifier)
          .setFlagOverride(
            DrivoFeatureFlagKeys.v20DynamicPricingSuggest,
            false,
          );
      final flagDisabledRes = await container
          .read(ownerPricingControllerProvider.notifier)
          .applySelectedDynamicSuggestion();
      expect(
        (flagDisabledRes as FailureResult<DynamicPricingSuggestion>).error.code,
        'DYNAMIC_PRICING_FLAG_DISABLED',
      );

      // Re-enable flag and switch to FLEET_STAFF -> RBAC blocks
      container
          .read(featureFlagsProvider.notifier)
          .setFlagOverride(DrivoFeatureFlagKeys.v20DynamicPricingSuggest, true);
      await container
          .read(ownerActiveFleetRoleProvider.notifier)
          .switchFleetRole(FleetMemberRole.fleetStaff);
      final staffBlocked = await container
          .read(ownerPricingControllerProvider.notifier)
          .applySelectedDynamicSuggestion();
      expect(staffBlocked.isFailure, isTrue);
    });

    test('OwnerTrackingController simulates Dual-GPS wire-cut -> L4 SOC <10m SLA & Police Pack', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(ownerTrackingControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final ctrl = container.read(ownerTrackingControllerProvider.notifier);
      await ctrl.loadTrackedVehicles();

      var state = container.read(ownerTrackingControllerProvider);
      expect(state.dualGpsSocEnabled, isTrue);
      expect(state.realtimeStreamConnected, isFalse);
      expect(
        state.selectedVehicle?.dualGpsHealth?.correlationVerdict,
        DualGpsCorrelationVerdict.normal,
      );
      expect(
        state.selectedVehicle?.dualGpsHealth?.hiddenLocationExposedToRenter,
        isFalse,
      );

      // Acknowledge before L4 incident exists -> fails cleanly
      expect((await ctrl.acknowledgeActiveSocL4Incident()).isFailure, isTrue);

      // Simulate PRIMARY_WIRED cut while SECONDARY_HIDDEN_BATTERY moves -> L4!
      final cutRes = await ctrl.simulateDualGpsWireCutTamper();
      expect(cutRes.isSuccess, isTrue);

      state = container.read(ownerTrackingControllerProvider);
      expect(state.realtimeStreamConnected, isTrue);
      expect(state.selectedVehicle?.riskSummary.level, SecurityAlertLevel.l4);
      expect(
        state.selectedVehicle?.dualGpsHealth?.correlationVerdict,
        DualGpsCorrelationVerdict.primaryPowerCutTamperL4,
      );
      expect(
        state.selectedVehicle?.dualGpsHealth?.activeSocIncident,
        isNotNull,
      );
      expect(state.selectedVehicle?.remoteEngineCutoffSupported, isFalse);

      // Acknowledge SOC L4 within <10m SLA + export Police Legal Pack
      final ackRes = await ctrl.acknowledgeActiveSocL4Incident();
      expect(ackRes.isSuccess, isTrue);
      expect(
        (ackRes as Success<SocL4SlaIncident>).value.isAcknowledged,
        isTrue,
      );

      final packRes = await ctrl.exportActivePoliceLegalPack();
      expect(packRes.isSuccess, isTrue);
      expect(
        (packRes as Success<SocL4SlaIncident>).value.policeLegalPackExported,
        isTrue,
      );
    });
  });
}
