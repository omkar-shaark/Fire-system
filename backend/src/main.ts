import { ConsoleLogger, Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from './app.module';
import { configureApp } from './app.setup';
import { AppConfig } from './common/app-config';

async function bootstrap() {
  // Checked first, so a bad setting gives a readable message and no stack.
  const { nodeEnv } = new AppConfig();
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    logger: new ConsoleLogger({ json: nodeEnv !== 'development' }),
  });
  const config = configureApp(app);
  await app.listen(config.port);
  new Logger('Bootstrap').log(`SAARK Fire API listening on port ${config.port} (${nodeEnv})`);
}

bootstrap().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
