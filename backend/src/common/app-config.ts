import { Global, Module } from '@nestjs/common';
import { config as loadDotenv } from 'dotenv';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

loadDotenv({ path: ['.env', '../.env'], quiet: true });

export const APP_VERSION: string = JSON.parse(
  readFileSync(join(__dirname, '..', '..', 'package.json'), 'utf8'),
).version;

type Env = Record<string, string | undefined>;

/**
 * Typed settings. Construction throws, and so stops the process, when
 * something required is missing or unsafe for the current environment.
 */
export class AppConfig {
  readonly nodeEnv: string;
  readonly isProduction: boolean;
  readonly port: number;
  readonly databaseUrl: string;
  readonly authProvider: string;
  readonly jwtSecret: string;
  readonly sessionTtlHours: number;
  readonly corsOrigins: string[];
  readonly trustProxyHops: number;
  readonly mqttUrl: string;
  readonly mqttUsername?: string;
  readonly mqttPassword?: string;
  readonly mqttCaFile?: string;
  readonly mqttClientId: string;
  readonly simulationEnabled: boolean;
  readonly staleTimeoutSeconds: number;
  readonly retentionDays: number;
  readonly maxFutureSkewSeconds: number;
  readonly maxMessageAgeHours: number;
  readonly support: { name: string; email: string; phone: string };

  constructor(env: Env = process.env) {
    const problems: string[] = [];
    const text = (key: string, fallback = '') => env[key]?.trim() || fallback;
    const required = (key: string) => {
      const value = text(key);
      if (!value) problems.push(`${key} is required`);
      return value;
    };
    const integer = (key: string, fallback: number, min: number, max: number) => {
      const raw = text(key, String(fallback));
      const value = Number(raw);
      if (!Number.isInteger(value) || value < min || value > max) {
        problems.push(`${key} must be a whole number from ${min} to ${max}`);
        return fallback;
      }
      return value;
    };
    const flag = (key: string) => {
      const raw = text(key, 'false').toLowerCase();
      if (raw !== 'true' && raw !== 'false') {
        problems.push(`${key} must be true or false`);
      }
      return raw === 'true';
    };

    this.nodeEnv = text('NODE_ENV', 'development');
    if (!['development', 'test', 'staging', 'production'].includes(this.nodeEnv)) {
      problems.push('NODE_ENV must be development, test, staging or production');
    }
    // Staging is held to the production rules, apart from allowing simulation.
    this.isProduction = this.nodeEnv === 'production';
    const hardened = this.isProduction || this.nodeEnv === 'staging';

    this.port = integer('PORT', 3000, 0, 65535);
    this.databaseUrl = required('DATABASE_URL');
    this.authProvider = text('AUTH_PROVIDER', 'local');
    this.jwtSecret = required('JWT_SECRET');
    if (this.jwtSecret && this.jwtSecret.length < 32) {
      problems.push('JWT_SECRET must be at least 32 characters');
    }
    this.sessionTtlHours = integer('SESSION_TTL_HOURS', 12, 1, 24 * 30);
    this.corsOrigins = text('CORS_ORIGINS')
      .split(',')
      .map((o) => o.trim())
      .filter(Boolean);
    this.trustProxyHops = integer('TRUST_PROXY_HOPS', 0, 0, 5);

    this.mqttUrl = required('MQTT_URL');
    this.mqttUsername = text('MQTT_USERNAME') || undefined;
    this.mqttPassword = text('MQTT_PASSWORD') || undefined;
    this.mqttCaFile = text('MQTT_CA_FILE') || undefined;
    this.mqttClientId = text('MQTT_CLIENT_ID', `saark-fire-backend-${this.nodeEnv}`);

    this.simulationEnabled = flag('SIMULATION_ENABLED');
    this.staleTimeoutSeconds = integer('CONTROLLER_STALE_TIMEOUT_SECONDS', 60, 2, 86400);
    this.retentionDays = integer('TELEMETRY_RETENTION_DAYS', 365, 0, 36500);
    this.maxFutureSkewSeconds = integer('MAX_FUTURE_SKEW_SECONDS', 120, 0, 86400);
    this.maxMessageAgeHours = integer('MAX_MESSAGE_AGE_HOURS', 168, 1, 8760);
    this.support = {
      name: text('SUPPORT_NAME', 'SAARK administrator'),
      email: text('SUPPORT_EMAIL'),
      phone: text('SUPPORT_PHONE'),
    };

    if (hardened) {
      if (!this.mqttUsername || !this.mqttPassword) {
        problems.push('MQTT_USERNAME and MQTT_PASSWORD are required');
      }
      const internalPlaintext = flag('MQTT_ALLOW_INTERNAL_PLAINTEXT');
      if (this.mqttUrl && !/^(mqtts|wss):/.test(this.mqttUrl) && !internalPlaintext) {
        problems.push(
          'MQTT_URL must use mqtts:// (or set MQTT_ALLOW_INTERNAL_PLAINTEXT=true when the broker is on the same private Docker network)',
        );
      }
      if (text('DEMO_USER_PASSWORD')) {
        problems.push('DEMO_USER_PASSWORD must not be set outside development');
      }
    }
    if (this.isProduction && this.simulationEnabled) {
      problems.push('SIMULATION_ENABLED must be false in production');
    }
    if (problems.length) {
      throw new Error(`Invalid configuration:\n  - ${problems.join('\n  - ')}`);
    }
  }
}

@Global()
@Module({
  providers: [{ provide: AppConfig, useFactory: () => new AppConfig() }],
  exports: [AppConfig],
})
export class AppConfigModule {}
