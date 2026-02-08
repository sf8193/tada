import { google } from "googleapis";
import db from "../db";

const oauth2Client = new google.auth.OAuth2(
  process.env.GMAIL_CLIENT_ID,
  process.env.GMAIL_CLIENT_SECRET,
  process.env.GMAIL_REDIRECT_URI
);

function loadTokens() {
  const row = db
    .query("SELECT access_token, refresh_token, expiry_date FROM gmail_tokens WHERE id = 1")
    .get() as { access_token: string; refresh_token: string; expiry_date: number } | null;
  if (row) {
    oauth2Client.setCredentials({
      access_token: row.access_token,
      refresh_token: row.refresh_token,
      expiry_date: row.expiry_date,
    });
  }
  return !!row;
}

function saveTokens(tokens: { access_token?: string | null; refresh_token?: string | null; expiry_date?: number | null }) {
  db.run(
    `INSERT OR REPLACE INTO gmail_tokens (id, access_token, refresh_token, expiry_date)
     VALUES (1, ?, ?, ?)`,
    [tokens.access_token ?? "", tokens.refresh_token ?? "", tokens.expiry_date ?? 0]
  );
}

// Listen for token refresh
oauth2Client.on("tokens", (tokens) => {
  saveTokens(tokens);
});

export function getAuthUrl(): string {
  return oauth2Client.generateAuthUrl({
    access_type: "offline",
    scope: ["https://www.googleapis.com/auth/gmail.readonly"],
    prompt: "consent",
  });
}

export async function handleCallback(code: string) {
  const { tokens } = await oauth2Client.getToken(code);
  oauth2Client.setCredentials(tokens);
  saveTokens(tokens);
}

export function isAuthenticated(): boolean {
  return loadTokens();
}

export interface GmailMessage {
  id: string;
  subject: string;
  sender: string;
  snippet: string;
  date: string;
}

export function getLastScanTime(): string | null {
  const row = db.query("SELECT MAX(scanned_at) as last_scan FROM email_items").get() as { last_scan: string | null } | null;
  return row?.last_scan || null;
}

export async function fetchRecentEmails(maxResults = 50): Promise<GmailMessage[]> {
  if (!loadTokens()) {
    throw new Error("Gmail not authenticated. Visit /api/email/auth first.");
  }

  const gmail = google.gmail({ version: "v1", auth: oauth2Client });

  // Only fetch emails since last scan
  const lastScan = getLastScanTime();
  let q = "is:inbox";
  if (lastScan) {
    const afterDate = new Date(lastScan);
    const epoch = Math.floor(afterDate.getTime() / 1000);
    q += ` after:${epoch}`;
  }

  const res = await gmail.users.messages.list({
    userId: "me",
    maxResults,
    q,
  });

  const messages: GmailMessage[] = [];
  for (const msg of res.data.messages || []) {
    const detail = await gmail.users.messages.get({
      userId: "me",
      id: msg.id!,
      format: "metadata",
      metadataHeaders: ["Subject", "From", "Date"],
    });

    const headers = detail.data.payload?.headers || [];
    const subject = headers.find((h) => h.name === "Subject")?.value || "(no subject)";
    const sender = headers.find((h) => h.name === "From")?.value || "unknown";
    const date = headers.find((h) => h.name === "Date")?.value || "";

    messages.push({
      id: msg.id!,
      subject,
      sender,
      snippet: detail.data.snippet || "",
      date,
    });
  }

  return messages;
}
