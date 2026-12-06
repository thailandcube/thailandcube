import postgres from 'postgres';

export const sql = postgres(process.env.DATABASE_URL!, {
  max: process.env.vercel ? 1 : 10,
  idle_timeout: 20,
});
