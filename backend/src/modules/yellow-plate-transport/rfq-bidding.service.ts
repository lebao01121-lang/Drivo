import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { CityCodeV2 } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import {
  PassengerManifestEntry,
  YellowPlateTransportService,
} from './yellow-plate-transport.service';

export interface RfqBidRecord {
  bidId: string;
  rfqId: string;
  enterpriseId: string;
  transportVehicleId: string;
  driverId: string;
  allInQuoteVnd: number;
  inclusionsNote: string | null;
  expiresAt: string;
  status: 'OPEN' | 'SELECTED' | 'CLOSED_LOST' | 'EXPIRED';
}

export interface RfqRecord {
  rfqId: string;
  customerUserId: string;
  eventType: 'MULTI_STOP' | 'WEDDING' | 'CORPORATE_EVENT';
  cityCode: CityCodeV2;
  itineraryStops: string[];
  startAt: string;
  endAt: string;
  passengerCount: number;
  notes: string | null;
  status: 'OPEN_FOR_BIDS' | 'AWARDED';
  winningBidId: string | null;
  bids: RfqBidRecord[];
}

@Injectable()
export class RfqBiddingService {
  private readonly rfqs = new Map<string, RfqRecord>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly transportService: YellowPlateTransportService,
  ) {}

  listRfqs(): RfqRecord[] {
    return Array.from(this.rfqs.values());
  }

  createRfq(
    customerUserId: string,
    input: {
      eventType: 'MULTI_STOP' | 'WEDDING' | 'CORPORATE_EVENT';
      cityCode: CityCodeV2;
      itineraryStops: string[];
      startAt: string;
      endAt: string;
      passengerCount: number;
      notes?: string;
    },
  ): RfqRecord {
    if (!this.featureFlagsService.isEnabled('flag_v20_rfq_events')) {
      throw new ForbiddenException({
        code: 'RFQ_EVENTS_FLAG_DISABLED',
        message: 'Feature flag flag_v20_rfq_events is disabled.',
      });
    }
    if (!Array.isArray(input.itineraryStops) || input.itineraryStops.length < 2) {
      throw new BadRequestException({
        code: 'RFQ_MIN_TWO_STOPS_REQUIRED',
        message: 'Multi-stop / event RFQ requires at least 2 itinerary stops.',
      });
    }
    const rfq: RfqRecord = {
      rfqId: `rfq-${randomUUID().slice(0, 8)}`,
      customerUserId,
      eventType: input.eventType,
      cityCode: input.cityCode,
      itineraryStops: input.itineraryStops,
      startAt: input.startAt,
      endAt: input.endAt,
      passengerCount: Math.max(1, Math.round(input.passengerCount)),
      notes: input.notes ?? null,
      status: 'OPEN_FOR_BIDS',
      winningBidId: null,
      bids: [],
    };
    this.rfqs.set(rfq.rfqId, rfq);
    return rfq;
  }

  submitBid(
    rfqId: string,
    input: {
      enterpriseId: string;
      transportVehicleId: string;
      driverId: string;
      allInQuoteVnd: number;
      ttlMinutes?: number;
      inclusionsNote?: string;
    },
  ): RfqBidRecord {
    const rfq = this.rfqs.get(rfqId);
    if (!rfq) {
      throw new NotFoundException({ code: 'RFQ_NOT_FOUND', message: `RFQ ${rfqId} not found.` });
    }
    if (rfq.status !== 'OPEN_FOR_BIDS') {
      throw new BadRequestException({
        code: 'RFQ_ALREADY_AWARDED',
        message: `RFQ ${rfqId} is no longer accepting bids.`,
      });
    }

    // ONLY verified Yellow-Plate partners with compliant vehicle & driver may bid!
    const vehicle = this.transportService.assertVehicleCompliant(input.transportVehicleId);
    if (vehicle.enterpriseId !== input.enterpriseId) {
      throw new ForbiddenException({
        code: 'RFQ_ENTERPRISE_VEHICLE_MISMATCH',
        message: 'Yellow-plate vehicle must belong to the bidding TransportEnterprise.',
      });
    }
    this.transportService.getDriverById(input.driverId);

    const defaultTtlMinutes = this.systemConfigService.getInteger(
      'transport.rfq_default_bid_ttl_minutes',
    );
    const ttlMinutes = Math.max(1, Math.round(input.ttlMinutes ?? defaultTtlMinutes));
    const bid: RfqBidRecord = {
      bidId: `bid-${randomUUID().slice(0, 8)}`,
      rfqId: rfq.rfqId,
      enterpriseId: input.enterpriseId,
      transportVehicleId: vehicle.vehicleId,
      driverId: input.driverId,
      allInQuoteVnd: Math.round(input.allInQuoteVnd),
      inclusionsNote: input.inclusionsNote ?? 'All-in xăng xe, tài xế, cầu đường & bảo hiểm hành khách',
      expiresAt: new Date(Date.now() + ttlMinutes * 60 * 1000).toISOString(),
      status: 'OPEN',
    };
    rfq.bids.push(bid);
    return bid;
  }

  selectBid(
    customerUserId: string,
    rfqId: string,
    bidId: string,
    input: { passengerManifest: PassengerManifestEntry[] },
  ) {
    const rfq = this.rfqs.get(rfqId);
    if (!rfq) {
      throw new NotFoundException({ code: 'RFQ_NOT_FOUND', message: `RFQ ${rfqId} not found.` });
    }
    if (rfq.status !== 'OPEN_FOR_BIDS') {
      throw new BadRequestException({
        code: 'RFQ_ALREADY_AWARDED',
        message: `RFQ ${rfqId} has already been awarded.`,
      });
    }

    const bid = rfq.bids.find((b) => b.bidId === bidId);
    if (!bid) {
      throw new NotFoundException({ code: 'RFQ_BID_NOT_FOUND', message: `Bid ${bidId} not found.` });
    }
    if (Date.now() > new Date(bid.expiresAt).getTime()) {
      bid.status = 'EXPIRED';
      throw new BadRequestException({
        code: 'RFQ_BID_EXPIRED',
        message: `Bid ${bidId} has exceeded its quote TTL.`,
      });
    }

    const durationMinutes = Math.min(
      180,
      Math.max(
        60,
        Math.round((new Date(rfq.endAt).getTime() - new Date(rfq.startAt).getTime()) / 60000),
      ),
    );
    const chauffeurBooking = this.transportService.createChauffeurBooking(customerUserId, {
      transportVehicleId: bid.transportVehicleId,
      driverId: bid.driverId,
      pickupLocation: rfq.itineraryStops[0],
      dropoffLocation: rfq.itineraryStops[rfq.itineraryStops.length - 1],
      startAt: rfq.startAt,
      estimatedDurationMinutes: durationMinutes,
      passengerManifest: input.passengerManifest,
      overrideAllInQuoteVnd: bid.allInQuoteVnd,
    });

    bid.status = 'SELECTED';
    const closedCompetingBidIds: string[] = [];
    for (const other of rfq.bids) {
      if (other.bidId !== bid.bidId && other.status === 'OPEN') {
        other.status = 'CLOSED_LOST';
        closedCompetingBidIds.push(other.bidId);
      }
    }
    rfq.status = 'AWARDED';
    rfq.winningBidId = bid.bidId;

    return {
      rfqId: rfq.rfqId,
      winningBidId: bid.bidId,
      chauffeurBooking,
      closedCompetingBidIds,
    };
  }
}
