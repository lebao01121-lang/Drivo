import { Controller, Get, Headers } from '@nestjs/common';
import { NotificationsService } from './notifications.service';

@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  @Get()
  listMyNotifications(@Headers('x-user-id') userId?: string) {
    return this.notificationsService.listForUser(userId ?? 'user-renter-001');
  }
}
