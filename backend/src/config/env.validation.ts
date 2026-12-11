// Pure, dependency-free validation of environment variables so it can be unit
// tested without installing the framework. Secrets are never defaults.

export interface AppEnv {
  nodeEnv: 'development' | 'test' | 'production';
  port: number;
  databaseUrl: string | undefined;
  jwtSecret: string | undefined;
}

type Env = Record<string, string | undefined>;

export function validateEnv(env: Env): AppEnv {
  const errors: string[] = [];

  const nodeEnv = (env.NODE_ENV ?? 'development') as AppEnv['nodeEnv'];
  if (!['development', 'test', 'production'].includes(nodeEnv)) {
    errors.push(`NODE_ENV must be development|test|production (got "${env.NODE_ENV}")`);
  }

  const portRaw = env.PORT ?? '3000';
  const port = Number(portRaw);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    errors.push(`PORT must be an integer between 1 and 65535 (got "${portRaw}")`);
  }

  const databaseUrl = env.DATABASE_URL || undefined;
  if (databaseUrl && !/^postgres(ql)?:\/\//.test(databaseUrl)) {
    errors.push('DATABASE_URL must start with postgres:// or postgresql://');
  }

  const jwtSecret = env.JWT_SECRET || undefined;
  if (jwtSecret && jwtSecret.length < 32) {
    errors.push('JWT_SECRET must be at least 32 characters');
  }

  if (nodeEnv === 'production') {
    if (!databaseUrl) errors.push('DATABASE_URL is required in production');
    if (!jwtSecret) errors.push('JWT_SECRET is required in production');
  }

  if (errors.length > 0) {
    throw new Error(`Invalid environment configuration:\n - ${errors.join('\n - ')}`);
  }
  return { nodeEnv, port, databaseUrl, jwtSecret };
}
