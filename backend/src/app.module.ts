import { Module } from '@nestjs/common';
import { HealthController } from './health/health.controller';

// Phase 2 adds: auth (developer only), remote-config, themes, announcements,
// content, media catalog, licences registry and audit log modules.
@Module({
  controllers: [HealthController],
})
export class AppModule {}
