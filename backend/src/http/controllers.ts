import { Body, Controller, Delete, Get, Headers, HttpCode, Inject, Param, Post, Put, Patch, Query, Req, Res } from '@nestjs/common';
import { APP_CONTEXT } from '../app-context';
import type { AppContext } from '../app-context';
import { badRequest, notFound, tooManyRequests } from '../common/errors';
import type { AuthContext } from '../auth/service';

function clientIp(req: any): string {
  return String(req.ip ?? req.socket?.remoteAddress ?? 'unknown');
}

function limit(rl: { hit(key: string): { allowed: boolean; retryAfterSec: number } }, key: string): void {
  const r = rl.hit(key);
  if (!r.allowed) throw tooManyRequests(r.retryAfterSec);
}

function parseLimit(raw: unknown, fallback: number, max: number): number {
  if (raw === undefined) return fallback;
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 1 || n > max) throw badRequest(`limit must be an integer between 1 and ${max}`);
  return n;
}

function parseVersion(raw: string): number {
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 1) throw badRequest('version must be a positive integer');
  return n;
}

async function authorize(ctx: AppContext, authHeader: string | undefined, permission: string): Promise<AuthContext> {
  const m = /^Bearer (.+)$/.exec(authHeader ?? '');
  const auth = await ctx.auth.authenticate(m ? m[1] : undefined);
  ctx.auth.require(auth, permission);
  return auth;
}

const actorOf = (a: AuthContext) => ({ adminId: a.admin.id, username: a.admin.username });

@Controller('v1')
export class PublicController {
  constructor(@Inject(APP_CONTEXT) private readonly ctx: AppContext) {}

  @Get('config')
  async config(@Req() req: any, @Res({ passthrough: true }) res: any, @Headers('if-none-match') inm?: string) {
    limit(this.ctx.publicLimiter, `pub:${clientIp(req)}`);
    const snap = await this.ctx.config.getCurrent();
    const etag = `"cfg-${snap.version}"`;
    res.setHeader('ETag', etag);
    res.setHeader('Cache-Control', 'no-cache');
    if (inm === etag) {
      res.status(304);
      return;
    }
    return { version: snap.version, updatedAt: snap.updatedAt, config: snap.config };
  }

  @Post('devices')
  @HttpCode(204)
  async registerDevice(@Req() req: any, @Body() body: any) {
    limit(this.ctx.publicLimiter, `dev:${clientIp(req)}`);
    await this.ctx.notifications.registerDevice(body);
  }

  @Delete('devices')
  @HttpCode(204)
  async unregisterDevice(@Req() req: any, @Body() body: any) {
    limit(this.ctx.publicLimiter, `dev:${clientIp(req)}`);
    await this.ctx.notifications.unregisterDevice(body);
  }

  @Get('messages')
  async messages(@Req() req: any, @Res({ passthrough: true }) res: any, @Query('platform') platform?: string, @Query('appVersion') appVersion?: string) {
    limit(this.ctx.publicLimiter, `pub:${clientIp(req)}`);
    res.setHeader('Cache-Control', 'no-cache');
    return { messages: await this.ctx.messages.listPublic(platform, appVersion) };
  }
}

@Controller('v1/admin/auth')
export class AdminAuthController {
  constructor(@Inject(APP_CONTEXT) private readonly ctx: AppContext) {}

  @Post('login')
  @HttpCode(200)
  async login(@Req() req: any, @Body() body: any, @Headers('user-agent') ua?: string) {
    limit(this.ctx.loginLimiter, `login:${clientIp(req)}`);
    return this.ctx.auth.login(body?.username, body?.password, String(ua ?? '').slice(0, 200));
  }

  @Post('refresh')
  @HttpCode(200)
  async refresh(@Req() req: any, @Body() body: any) {
    limit(this.ctx.loginLimiter, `refresh:${clientIp(req)}`);
    return this.ctx.auth.refresh(body?.refreshToken);
  }

  @Post('logout')
  @HttpCode(204)
  async logout(@Headers('authorization') auth?: string): Promise<void> {
    const m = /^Bearer (.+)$/.exec(auth ?? '');
    await this.ctx.auth.logout(await this.ctx.auth.authenticate(m ? m[1] : undefined));
  }
}

@Controller('v1/admin')
export class AdminController {
  constructor(@Inject(APP_CONTEXT) private readonly ctx: AppContext) {}

  @Get('me')
  async me(@Headers('authorization') auth?: string) {
    const a = await authorize(this.ctx, auth, 'config:read').catch(async (e) => {
      if (e?.status === 403) return null;
      throw e;
    });
    if (a) return { admin: a.admin };
    const m = /^Bearer (.+)$/.exec(auth ?? '');
    return { admin: (await this.ctx.auth.authenticate(m ? m[1] : undefined)).admin };
  }

  // ---- remote config
  @Get('config')
  async getConfig(@Headers('authorization') auth?: string) {
    await authorize(this.ctx, auth, 'config:read');
    return this.ctx.config.getCurrent();
  }

  @Put('config')
  async putConfig(@Headers('authorization') auth: string | undefined, @Body() body: any) {
    const a = await authorize(this.ctx, auth, 'config:write');
    return this.ctx.config.update(actorOf(a), { config: body?.config, baseVersion: body?.baseVersion, note: body?.note });
  }

  @Get('config/versions')
  async versions(@Headers('authorization') auth: string | undefined, @Query('limit') lim?: string) {
    await authorize(this.ctx, auth, 'config:read');
    return { versions: await this.ctx.config.listVersions(parseLimit(lim, 50, 200)) };
  }

  @Get('config/versions/:version')
  async version(@Headers('authorization') auth: string | undefined, @Param('version') v: string) {
    await authorize(this.ctx, auth, 'config:read');
    return this.ctx.config.getVersion(parseVersion(v));
  }

  @Post('config/rollback')
  @HttpCode(200)
  async rollback(@Headers('authorization') auth: string | undefined, @Body() body: any) {
    const a = await authorize(this.ctx, auth, 'config:write');
    return this.ctx.config.rollback(actorOf(a), { toVersion: body?.toVersion, note: body?.note });
  }

  // ---- announcements
  @Get('messages')
  async listMessages(@Headers('authorization') auth?: string) {
    await authorize(this.ctx, auth, 'messages:read');
    return { messages: await this.ctx.messages.listAdmin() };
  }

  @Get('messages/:id')
  async getMessage(@Headers('authorization') auth: string | undefined, @Param('id') id: string) {
    await authorize(this.ctx, auth, 'messages:read');
    return this.ctx.messages.get(id);
  }

  @Post('messages')
  async createMessage(@Headers('authorization') auth: string | undefined, @Body() body: any) {
    const a = await authorize(this.ctx, auth, 'messages:write');
    return this.ctx.messages.create(actorOf(a), body);
  }

  @Patch('messages/:id')
  async updateMessage(@Headers('authorization') auth: string | undefined, @Param('id') id: string, @Body() body: any) {
    const a = await authorize(this.ctx, auth, 'messages:write');
    return this.ctx.messages.update(actorOf(a), id, body);
  }

  @Delete('messages/:id')
  @HttpCode(204)
  async deleteMessage(@Headers('authorization') auth: string | undefined, @Param('id') id: string): Promise<void> {
    const a = await authorize(this.ctx, auth, 'messages:write');
    await this.ctx.messages.remove(actorOf(a), id);
  }

  // ---- audit
  @Get('notifications')
  async notifications(@Headers('authorization') auth?: string) {
    await authorize(this.ctx, auth, 'notifications:read');
    return { notifications: await this.ctx.notifications.list(), devices: await this.ctx.notifications.stats() };
  }

  @Post('notifications')
  async createNotification(@Headers('authorization') auth: string | undefined, @Body() body: any) {
    const a = await authorize(this.ctx, auth, 'notifications:write');
    return this.ctx.notifications.create(actorOf(a), body);
  }

  @Post('notifications/:id/send')
  async sendNotification(@Headers('authorization') auth: string | undefined, @Param('id') id: string) {
    const a = await authorize(this.ctx, auth, 'notifications:write');
    return this.ctx.notifications.send(actorOf(a), id);
  }

  @Get('audit')
  async audit(@Headers('authorization') auth: string | undefined, @Query('limit') lim?: string) {
    await authorize(this.ctx, auth, 'audit:read');
    return { entries: await this.ctx.audit.list(parseLimit(lim, 100, 500)) };
  }
}

export { notFound };
