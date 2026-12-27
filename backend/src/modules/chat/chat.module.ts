import { Module } from '@nestjs/common';
import { BookingsModule } from '../bookings/bookings.module';
import { ChatController } from './chat.controller';
import { ChatModerationService } from './chat-moderation.service';

@Module({
  imports: [BookingsModule],
  controllers: [ChatController],
  providers: [ChatModerationService],
  exports: [ChatModerationService],
})
export class ChatModule {}
