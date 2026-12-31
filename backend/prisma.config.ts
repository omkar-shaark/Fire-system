import { config } from 'dotenv';
import { defineConfig } from 'prisma/config';

// One .env at the project root serves Docker Compose, the backend and Prisma.
config({ path: ['.env', '../.env'], quiet: true });

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
});
