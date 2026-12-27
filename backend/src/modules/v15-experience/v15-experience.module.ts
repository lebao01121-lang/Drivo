import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { LedgerModule } from '../ledger/ledger.module';
import { PricingModule } from '../pricing/pricing.module';
import { VehiclesModule } from '../vehicles/vehicles.module';
import { FineSupportPilotService } from './fine-support-pilot.service';
import { MicroClaimService } from './micro-claim.service';
import { MultiRtbAndPackagesService } from './multi-rtb-and-packages.service';
import { OfferService } from './offer.service';
import { V15ExperienceController } from './v15-experience.controller';

@Module({
  imports: [AuthModule, VehiclesModule, PricingModule, BookingsModule, LedgerModule],
  controllers: [V15ExperienceController],
  providers: [
    OfferService,
    MicroClaimService,
    MultiRtbAndPackagesService,
    FineSupportPilotService,
  ],
  exports: [
    OfferService,
    MicroClaimService,
    MultiRtbAndPackagesService,
    FineSupportPilotService,
  ],
})
export class V15ExperienceModule {}
