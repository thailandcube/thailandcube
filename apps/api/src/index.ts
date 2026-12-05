import { Elysia } from 'elysia'

const app = new Elysia()
  .get('/', () => ({ ok: true, message: 'Hello from Elysia' }))
  .listen(2009);

console.log(`🦊 Elysia is running at ${app.server?.hostname}:${app.server?.port}`);

export default app;
