import { Module } from '@nestjs/common';
import { IdempotencyStore } from '../../common/idempotency.store';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';

@Module({
  controllers: [AuthController],
  providers: [AuthService, IdempotencyStore],
  exports: [AuthService, IdempotencyStore],
})
export class AuthModule {}
