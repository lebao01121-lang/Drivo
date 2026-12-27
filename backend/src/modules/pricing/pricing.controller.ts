import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { VehiclesService } from '../vehicles/vehicles.service';
import { PricingService } from './pricing.service';

@Controller('pricing')
export class PricingController {
  constructor(
    private readonly pricingService: PricingService,
    private readonly vehiclesService: VehiclesService,
  ) {}

  @Post('quotes')
  createQuote(
    @Body()
    body: {
      vehicleId: string;
      startAt: string;
      endAt: string;
      deliveryFeeVnd?: number;
      voucherDiscountVnd?: number;
      ownerIsTrusted?: boolean;
    },
  ) {
    return this.pricingService.createQuote({
      vehicleId: body.vehicleId,
      startAt: new Date(body.startAt),
      endAt: new Date(body.endAt),
      deliveryFeeVnd: body.deliveryFeeVnd,
      voucherDiscountVnd: body.voucherDiscountVnd,
      ownerIsTrusted: body.ownerIsTrusted,
    });
  }

  @Post('delivery-fee')
  @HttpCode(200)
  calculateDeliveryFee(
    @Body()
    body: {
      vehicleId: string;
      targetLatitude: number;
      targetLongitude: number;
    },
  ) {
    return this.vehiclesService.calculateDeliveryFee(
      body.vehicleId,
      body.targetLatitude,
      body.targetLongitude,
    );
  }
}
