import { Body, Controller, Headers, HttpCode, Post, UseInterceptors } from '@nestjs/common';
import { PaymentChannel, PaymentStep } from '../../common/domain.enums';
import { SkipAppCheck } from '../../common/guards/app-check.guard';
import { RateLimitBucket } from '../../common/guards/tiered-rate-limit.guard';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { PspIpnSignablePayload } from './hmac-verifier.service';
import { PaymentsService } from './payments.service';

@Controller()
export class PaymentsController {
  constructor(private readonly paymentsService: PaymentsService) {}

  @Post('payments/intents')
  @UseInterceptors(IdempotencyInterceptor)
  createIntent(
    @Body()
    body: {
      bookingId: string;
      paymentStep: PaymentStep;
      channel?: PaymentChannel;
    },
  ) {
    return this.paymentsService.createPaymentIntent(body);
  }

  @Post('webhooks/psp/ipn')
  @HttpCode(200)
  @SkipAppCheck()
  @RateLimitBucket('webhook_ipn')
  handleIpn(
    @Headers('x-drivo-signature') signature: string | undefined,
    @Body() payload: PspIpnSignablePayload,
  ) {
    return this.paymentsService.handlePspIpn(payload, signature);
  }

  @Post('payments/sandbox/trigger-ipn')
  @HttpCode(200)
  triggerSandboxIpn(
    @Body()
    body: {
      intentId: string;
      bookingId: string;
      amountVnd: number;
      status?: 'SUCCEEDED' | 'FAILED';
    },
  ) {
    return this.paymentsService.triggerSandboxIpn(body);
  }
}
