import { Elysia, t } from 'elysia';
import { sql } from '../../utils/db';
import {
  buildWcaAuthorizeUrl,
  createPkcePair,
  exchangeWcaAuthCode,
  randomToken,
  sha256Hex,
  upsertWcaUser,
} from './service';

const IS_PROD = process.env.NODE_ENV === 'production';
const SESSION_TTL_SEC = 60 * 60 * 24 * 30; // 30 days
const WEB_URL = process.env.WEB_URL ?? 'http://localhost:2007';

export interface AuthUser {
  id: number;
  role: 'user' | 'admin' | 'delegate' | 'superuser';
  wcaId: string | null;
  name: string;
  region: string;
}

export const authPlugin = new Elysia({ name: 'auth-plugin' }).derive(
  { as: 'global' },
  async ({ cookie: { session } }) => {
    const raw = session?.value;
    if (!raw || typeof raw !== 'string')
      return { user: null as AuthUser | null, tokenHash: null as string | null };

    const tokenHash = await sha256Hex(raw);
    const [row] = await sql < AuthUser[]> `
      SELECT u.user_id AS id, u.role, c.wca_id AS "wcaId", c.name, c.region
      FROM sessions s
      JOIN users u ON u.user_id = s.user_id
      JOIN competitors c ON c.user_id = u.user_id
      WHERE s.token_hash = ${tokenHash} AND s.expires_at > NOW()
    `;

    return {
      user: row ?? null,
      tokenHash: row ? tokenHash : null,
    };
  }
);

export const auth = new Elysia({ prefix: '/auth' })
  .use(authPlugin)
  .get('/login', async ({ cookie: { oauth_state, oauth_pkce }, redirect }) => {
    const state = randomToken(32);
    const { verifier, challenge } = await createPkcePair();

    const tempOpts = {
      httpOnly: true,
      sameSite: 'lax' as const,
      secure: IS_PROD,
      path: '/',
      maxAge: 600,
    };
    oauth_state.set({ value: state, ...tempOpts });
    oauth_pkce.set({ value: verifier, ...tempOpts });

    return redirect(buildWcaAuthorizeUrl(state, challenge));
  })

  .get(
    '/callback',
    async ({ query, cookie: { oauth_state, oauth_pkce, session }, redirect, status }) => {
      if (query.error) {
        return redirect(`${WEB_URL}/?authError=${encodeURIComponent(query.error)}`);
      }

      const expectedState = oauth_state.value;
      const codeVerifier = oauth_pkce.value;
      oauth_state.remove();
      oauth_pkce.remove();

      if (!query.code || !expectedState || !codeVerifier || query.state !== expectedState) {
        return status(400, { error: 'Invalid OAuth state or code' });
      }

      const tokens = await exchangeWcaAuthCode(query.code, String(codeVerifier));
      const userId = await upsertWcaUser(tokens.access_token);

      const rawSession = randomToken(32);
      const tokenHash = await sha256Hex(rawSession);

      await sql`
        INSERT INTO sessions (
          token_hash,
          user_id,
          wca_access_token,
          wca_refresh_token,
          wca_expires_at,
          expires_at
        )
        VALUES (
          ${tokenHash},
          ${userId},
          ${tokens.access_token},
          ${tokens.refresh_token},
          ${new Date(Date.now() + tokens.expires_in * 1000)},
          ${new Date(Date.now() + SESSION_TTL_SEC * 1000)}
        )
      `;

      if (Math.random() < 0.05) {
        await sql`DELETE FROM sessions WHERE expires_at <= NOW()`.catch((err) =>
          console.error('Failed to prune expired sessions:', err),
        );
      }

      session.set({
        value: rawSession,
        httpOnly: true,
        sameSite: 'lax',
        secure: IS_PROD,
        path: '/',
        maxAge: SESSION_TTL_SEC,
      });

      return redirect(WEB_URL);
    },
    {
      query: t.Object({
        code: t.Optional(t.String()),
        state: t.Optional(t.String()),
        error: t.Optional(t.String()),
      }),
    },
  )

  .get('/me', ({ user, status }) => {
    if (!user) return status(401, { user: null });
    return { user };
  })

  .post('/logout', async ({ cookie: { session }, tokenHash }) => {
    if (tokenHash)
      await sql`DELETE FROM sessions WHERE token_hash = ${tokenHash}`;

    session.remove();
    return { ok: true };
  });
