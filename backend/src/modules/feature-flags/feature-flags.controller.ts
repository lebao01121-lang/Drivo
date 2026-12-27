import { Body, Controller, Get, Put } from '@nestjs/common';
import { FeatureFlagsConfig, FeatureFlagsService } from './feature-flags.service';

@Controller()
export class FeatureFlagsController {
  constructor(private readonly featureFlagsService: FeatureFlagsService) {}

  @Get('feature-flags')
  getFeatureFlags() {
    return this.featureFlagsService.getFeatureFlags();
  }

  @Put('admin/feature-flags')
  updateFeatureFlags(@Body() body: Partial<FeatureFlagsConfig>) {
    return this.featureFlagsService.updateFeatureFlags(body);
  }
}
