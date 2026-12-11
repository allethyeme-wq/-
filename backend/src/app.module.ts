import { Module } from '@nestjs/common';
import type { DynamicModule } from '@nestjs/common';
import { APP_CONTEXT } from './app-context';
import type { AppContext } from './app-context';
import { HealthController } from './health/health.controller';
import { AdminAuthController, AdminController, PublicController } from './http/controllers';

@Module({})
export class AppModule {
  static forContext(ctx: AppContext): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, PublicController, AdminAuthController, AdminController],
      providers: [{ provide: APP_CONTEXT, useValue: ctx }],
    };
  }
}
