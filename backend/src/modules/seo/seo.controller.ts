import { Body, Controller, Get, Post, Query } from '@nestjs/common';
import { SeoService } from './seo.service';

@Controller()
export class SeoController {
  constructor(private readonly seoService: SeoService) {}

  @Get('seo/districts')
  listDistricts() {
    return this.seoService.listDistricts();
  }

  @Get('seo/models')
  listModels() {
    return this.seoService.listModels();
  }

  @Get('seo/vehicles')
  listVehicles(@Query('district') district?: string, @Query('model') model?: string) {
    return this.seoService.listVehicles({ district, model });
  }

  @Post('leads/long-term-rental')
  submitLongTermLead(
    @Body()
    body: {
      fullName: string;
      phoneNumber: string;
      preferredDurationMonths: number;
      preferredModel?: string;
      district?: string;
      note?: string;
    },
  ) {
    return this.seoService.submitLongTermLead(body);
  }
}
