import { Body, Controller, Post, UseInterceptors } from '@nestjs/common';
import { IdempotencyInterceptor } from '../../common/idempotency.interceptor';
import { HandoverInput, HandoverService } from './handover.service';

@Controller('handovers')
export class HandoverController {
  constructor(private readonly handoverService: HandoverService) {}

  @Post()
  @UseInterceptors(IdempotencyInterceptor)
  submitHandover(@Body() body: HandoverInput) {
    return this.handoverService.submitHandover(body);
  }
}
