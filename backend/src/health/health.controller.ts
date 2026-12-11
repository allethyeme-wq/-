import { Controller, Get } from '@nestjs/common';

@Controller('health')
export class HealthController {
  @Get()
  check(): { status: 'ok'; service: string; time: string } {
    return { status: 'ok', service: 'mishkat-backend', time: new Date().toISOString() };
  }
}
