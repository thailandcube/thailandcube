import { sql } from '../../utils/db';

const WCA_URL = process.env.WCA_URL!;
const WCA_CLIENT_ID = process.env.WCA_CLIENT_ID!;
const WCA_CLIENT_SECRET = process.env.WCA_CLIENT_SECRET!;
const WCA_REDIRECT_URI = process.env.WCA_REDIRECT_URI!;

interface SessionTokenRow {
  wca_access_token: string;
  wca_refresh_token: string;
  wca_expires_at: string;
}

const toBase64Url = (bytes: Uint8Array) => Buffer.from(bytes).toString('base64url');

export const randomToken = (bytes = 32) => toBase64Url(crypto.getRandomValues(new Uint8Array(bytes)));

export async function sha256Hex(input: string): Promise<string> {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return Buffer.from(hash).toString('hex');
}

export async function createPkcePair() {
  const verifier = randomToken(32);
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier));
  const challenge = toBase64Url(new Uint8Array(digest));
  return { verifier, challenge };
}

export function buildWcaAuthorizeUrl(state: string, codeChallenge: string) {
  const params = new URLSearchParams({
    client_id: WCA_CLIENT_ID,
    redirect_uri: WCA_REDIRECT_URI,
    response_type: 'code',
    scope: 'public manage_competitions email dob',
    state,
    code_challenge: codeChallenge,
    code_challenge_method: 'S256',
  });
  return `${WCA_URL}/oauth/authorize?${params.toString()}`;
}

export async function exchangeWcaAuthCode(code: string, codeVerifier: string) {
  const res = await fetch(`${WCA_URL}/oauth/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'authorization_code',
      client_id: WCA_CLIENT_ID,
      client_secret: WCA_CLIENT_SECRET,
      redirect_uri: WCA_REDIRECT_URI,
      code,
      code_verifier: codeVerifier,
    }),
  });

  if (!res.ok)
    throw new Error(`WCA token exchange failed: ${res.status}`);

  return res.json() as Promise<{
    access_token: string;
    refresh_token: string;
    expires_in: number;
  }>;
}

export async function upsertWcaUser(accessToken: string) {
  const meRes = await fetch(`${WCA_URL}/api/v0/me`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!meRes.ok)
    throw new Error(`Failed to fetch /api/v0/me: ${meRes.status}`);

  const { me } = await meRes.json();

  const userRes = await fetch(`${WCA_URL}/api/v0/users/${me.id}`);
  if (!userRes.ok) throw new Error(`Failed to fetch user ${me.id}: ${userRes.status}`);
  const { user } = await userRes.json();

  const userId = Number(me.id);

  await sql.begin(async (tx) => {
    await tx`
      INSERT INTO users (user_id) VALUES (${userId})
      ON CONFLICT (user_id) DO NOTHING
    `;
    await tx`
      INSERT INTO competitors (user_id, wca_id, name, region)
      VALUES (${userId}, ${user.wca_id ?? null}, ${user.name}, ${user.country.iso2})
      ON CONFLICT (user_id) DO UPDATE SET
        wca_id = EXCLUDED.wca_id,
        name = EXCLUDED.name,
        region = EXCLUDED.region
    `;
  });

  return userId;
}

export async function getValidWcaToken(tokenHash: string): Promise<string | null> {
  const [session] = await sql<SessionTokenRow[]>`
    SELECT wca_access_token, wca_refresh_token, wca_expires_at
    FROM sessions
    WHERE token_hash = ${tokenHash} AND expires_at > NOW()
  `;

  if (!session)
    return null;

  const expiresAtMs = new Date(session.wca_expires_at).getTime();
  if (Date.now() < expiresAtMs - 300_000)
    return session.wca_access_token;

  const res = await fetch(`${WCA_URL}/oauth/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'refresh_token',
      client_id: WCA_CLIENT_ID,
      client_secret: WCA_CLIENT_SECRET,
      refresh_token: session.wca_refresh_token,
    }),
  });

  if (!res.ok)
    return null;

  const refreshed = await res.json();
  const newRefresh = refreshed.refresh_token ?? session.wca_refresh_token;
  const newExpiresAt = new Date(Date.now() + refreshed.expires_in * 1000);

  await sql`
    UPDATE sessions
    SET wca_access_token = ${refreshed.access_token},
      wca_refresh_token = ${newRefresh},
      wca_expires_at = ${newExpiresAt}
    WHERE token_hash = ${tokenHash}
  `;

  return refreshed.access_token;
}
