import { OAuth2Client } from "google-auth-library";

const googleClient = new OAuth2Client();
const cookieName = "ipod_google_session";
const allowedOrigin = process.env.APP_ORIGIN || "https://ipoddd.netlify.app";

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

function sessionCookie(token, maxAge) {
  return `${cookieName}=${encodeURIComponent(token)}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAge}`;
}

function readCookie(event, name) {
  const header = event.headers?.cookie || event.headers?.Cookie || "";
  const entry = header.split(";").map((part) => part.trim()).find((part) => part.startsWith(`${name}=`));
  if (!entry) return null;
  try { return decodeURIComponent(entry.slice(name.length + 1)); } catch { return null; }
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
    exp: payload.exp || 0,
  };
}

export async function handler(event) {
  const clientId = process.env.GOOGLE_CLIENT_ID;
  const method = event.httpMethod;

  if (method === "GET" && event.queryStringParameters?.config === "1") {
    return response(200, { clientId: clientId || "" });
  }

  if (method === "GET") {
    if (!clientId) return response(503, { error: "Google OAuth er ikke konfigurert." });
    const token = readCookie(event, cookieName);
    if (!token) return response(200, { user: null });
    try {
      const user = await verifiedUser(token, clientId);
      if (!user || user.exp <= Math.floor(Date.now() / 1000)) {
        return response(200, { user: null }, { "Set-Cookie": sessionCookie("", 0) });
      }
      const { exp, ...publicUser } = user;
      return response(200, { user: publicUser });
    } catch {
      return response(200, { user: null }, { "Set-Cookie": sessionCookie("", 0) });
    }
  }

  if (method === "DELETE") {
    return response(200, { ok: true }, { "Set-Cookie": sessionCookie("", 0) });
  }

  if (method !== "POST") return response(405, { error: "Metoden støttes ikke." }, { Allow: "GET, POST, DELETE" });
  if (event.headers?.origin !== allowedOrigin) return response(403, { error: "Ugyldig forespørsel." });
  if (!clientId) return response(503, { error: "Google OAuth er ikke konfigurert i Netlify." });

  let credential;
  try { credential = JSON.parse(event.body || "{}").credential; } catch { credential = null; }
  if (typeof credential !== "string" || credential.length > 12_000) {
    return response(400, { error: "Google svarte med en ugyldig innlogging." });
  }

  try {
    const user = await verifiedUser(credential, clientId);
    if (!user) return response(401, { error: "Google-kontoen kunne ikke bekreftes." });
    const maxAge = Math.max(1, Math.min(3600, user.exp - Math.floor(Date.now() / 1000)));
    const { exp, ...publicUser } = user;
    return response(200, { user: publicUser }, { "Set-Cookie": sessionCookie(credential, maxAge) });
  } catch {
    return response(401, { error: "Google-innloggingen er ugyldig eller utløpt." });
  }
}
