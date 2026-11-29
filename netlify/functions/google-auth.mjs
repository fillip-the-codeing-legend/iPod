import { createHmac, timingSafeEqual } from "node:crypto";
import { OAuth2Client } from "google-auth-library";

const googleClient = new OAuth2Client();
const cookieName = "ipod_google_session";
const allowedOrigin = process.env.APP_ORIGIN || "https://fillip.site";
const day = 60 * 60 * 24;
const rememberedSessionAge = 30 * day;
const browserSessionAge = 12 * 60 * 60;

function response(statusCode, body, headers = {}) {
  return {
    statusCode,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...headers,
    },
    body: JSON.stringify(body),
  };
}

function failure(statusCode, message, headers = {}) {
  return response(statusCode, { code: statusCode, error: message }, headers);
}

function sessionCookie(token, maxAge) {
  const persistent = maxAge ? `; Max-Age=${maxAge}` : "";
  return `${cookieName}=${encodeURIComponent(token)}; Path=/; HttpOnly; Secure; SameSite=Lax${persistent}`;
}

function clearSessionCookie() {
  return `${cookieName}=; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=0`;
}

function readCookie(event, name) {
  const header = event.headers?.cookie || event.headers?.Cookie || "";
  const entry = header.split(";").map((part) => part.trim()).find((part) => part.startsWith(`${name}=`));
  if (!entry) return null;
  try { return decodeURIComponent(entry.slice(name.length + 1)); } catch { return null; }
}

function signature(payload, secret) {
  return createHmac("sha256", secret).update(payload).digest("base64url");
}

function issueSession(user, rememberMe, secret) {
  const maxAge = rememberMe ? rememberedSessionAge : browserSessionAge;
  const body = Buffer.from(JSON.stringify({
    user: { id: user.id, email: user.email, name: user.name, picture: user.picture },
    exp: Math.floor(Date.now() / 1000) + maxAge,
  })).toString("base64url");
  return { token: `${body}.${signature(body, secret)}`, maxAge: rememberMe ? maxAge : null };
}

function readSession(token, secret) {
  if (!token || !secret) return null;
  const [body, suppliedSignature, extra] = token.split(".");
  if (!body || !suppliedSignature || extra !== undefined) return null;
  const expected = Buffer.from(signature(body, secret));
  const actual = Buffer.from(suppliedSignature);
  if (expected.length !== actual.length || !timingSafeEqual(expected, actual)) return null;
  try {
    const payload = JSON.parse(Buffer.from(body, "base64url").toString("utf8"));
    if (!payload.user?.id || !payload.user?.email || !Number.isInteger(payload.exp) || payload.exp <= Math.floor(Date.now() / 1000)) return null;
    return payload.user;
  } catch {
    return null;
  }
}

async function verifiedUser(token, clientId) {
  const ticket = await googleClient.verifyIdToken({ idToken: token, audience: clientId });
  const payload = ticket.getPayload();
  if (!payload?.sub || !payload.email || payload.email_verified !== true) return null;
  return {
    id: payload.sub,
    email: payload.email,
    name: payload.name || payload.email,
    picture: payload.picture || null,
  };
}

export async function handler(event) {
  const clientId = process.env.GOOGLE_CLIENT_ID;
  const sessionSecret = process.env.SESSION_SECRET;
  const method = event.httpMethod;

  if (method === "GET" && event.queryStringParameters?.config === "1") {
    return response(200, { clientId: clientId || "", sessionReady: Boolean(sessionSecret) });
  }

  if (method === "GET") {
    if (!clientId) return failure(503, "Google-innloggingen er ikke konfigurert.");
    if (!sessionSecret) return failure(503, "Øktlagring er ikke konfigurert.");
    const user = readSession(readCookie(event, cookieName), sessionSecret);
    if (!user) return response(200, { user: null }, { "Set-Cookie": clearSessionCookie() });
    return response(200, { user });
  }

  if (method === "DELETE") {
    return response(200, { ok: true }, { "Set-Cookie": clearSessionCookie() });
  }

  if (method !== "POST") return failure(405, "Metoden støttes ikke.", { Allow: "GET, POST, DELETE" });
  if (event.headers?.origin !== allowedOrigin) return failure(403, "Ugyldig forespørsel.");
  if (!clientId) return failure(503, "Google-innloggingen er ikke konfigurert i Netlify.");
  if (!sessionSecret) return failure(503, "Øktlagring er ikke konfigurert i Netlify.");

  let body;
  try { body = JSON.parse(event.body || "{}"); }
  catch { return failure(400, "Innloggingsforespørselen hadde ugyldig JSON."); }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return failure(400, "Innloggingsforespørselen mangler gyldige data.");
  }
  const credential = body.credential;
  if (typeof credential !== "string" || credential.length > 12_000) {
    return failure(400, "Google svarte med en ugyldig innlogging.");
  }

  try {
    const user = await verifiedUser(credential, clientId);
    if (!user) return failure(401, "Google-kontoen kunne ikke bekreftes.");
    const { token, maxAge } = issueSession(user, body.rememberMe === true, sessionSecret);
    return response(200, { user }, { "Set-Cookie": sessionCookie(token, maxAge) });
  } catch (error) {
    const providerUnavailable = error?.response?.status >= 500 ||
      ["ENOTFOUND", "ECONNRESET", "ETIMEDOUT", "EAI_AGAIN"].includes(error?.code);
    if (providerUnavailable) {
      return failure(503, "Google kan ikke nås akkurat nå. Prøv igjen senere.");
    }
    return failure(401, "Google-innloggingen er ugyldig eller utløpt.");
  }
}
