import { Hono } from "hono";
import { v4 as uuid } from "uuid";
import db from "../db";
import { getAuthUrl, handleCallback, isAuthenticated, fetchRecentEmails } from "../services/gmail";
import { analyzeEmails } from "../services/claude";

const app = new Hono();

// Start Gmail OAuth flow
app.get("/auth", (c) => {
  const url = getAuthUrl();
  return c.redirect(url);
});

// OAuth callback
app.get("/callback", async (c) => {
  const code = c.req.query("code");
  if (!code) return c.json({ error: "No code provided" }, 400);
  await handleCallback(code);
  return c.json({ ok: true, message: "Gmail connected" });
});

// Check if Gmail is connected
app.get("/status", (c) => {
  return c.json({ connected: isAuthenticated() });
});

// Scan inbox since last scan, analyze with Claude, auto-create tasks
app.post("/scan", async (c) => {
  const emails = await fetchRecentEmails();

  if (emails.length === 0) {
    return c.json({ tasksCreated: 0, skipped: 0, emails: [] });
  }

  // Filter out emails we've already scanned
  const newEmails = emails.filter((e) => {
    const existing = db.query("SELECT id FROM email_items WHERE gmail_id = ?").get(e.id);
    return !existing;
  });

  if (newEmails.length === 0) {
    return c.json({ tasksCreated: 0, skipped: 0, emails: [] });
  }

  const analyses = await analyzeEmails(
    newEmails.map((e) => ({ subject: e.subject, sender: e.sender, snippet: e.snippet }))
  );

  let tasksCreated = 0;
  let skipped = 0;
  const results: { subject: string; sender: string; action: string; taskCreated: boolean }[] = [];

  newEmails.forEach((email, i) => {
    const analysis = analyses[i] ?? { summary: "", priority: 3, suggestedAction: "", needsResponse: false };
    const emailId = uuid();

    // Store the email analysis
    db.run(
      `INSERT OR REPLACE INTO email_items (id, gmail_id, subject, sender, snippet, ai_summary, ai_priority, ai_suggested_action, needs_response, scanned_at)
       VALUES (
         COALESCE((SELECT id FROM email_items WHERE gmail_id = ?), ?),
         ?, ?, ?, ?, ?, ?, ?, ?, datetime('now')
       )`,
      [email.id, emailId, email.id, email.subject, email.sender, email.snippet, analysis.summary, analysis.priority, analysis.suggestedAction, analysis.needsResponse ? 1 : 0]
    );

    // Auto-create task if it needs action
    if (analysis.needsResponse || (analysis.priority <= 2 && analysis.suggestedAction)) {
      const taskId = uuid();
      const cleanSender = email.sender.includes("<")
        ? email.sender.split("<")[0].trim()
        : email.sender;

      db.run(
        `INSERT INTO tasks (id, title, notes, priority, source)
         VALUES (?, ?, ?, ?, 'email')`,
        [taskId, analysis.suggestedAction || `Respond to: ${email.subject}`, `From: ${cleanSender}\nRe: ${email.subject}\n\n${analysis.summary}`, analysis.priority]
      );

      const storedEmailId = (db.query("SELECT id FROM email_items WHERE gmail_id = ?").get(email.id) as { id: string })?.id;
      if (storedEmailId) {
        db.run("UPDATE email_items SET created_task_id = ? WHERE id = ?", [taskId, storedEmailId]);
      }

      tasksCreated++;
      results.push({ subject: email.subject, sender: cleanSender, action: analysis.suggestedAction, taskCreated: true });
    } else {
      skipped++;
      results.push({ subject: email.subject, sender: email.sender, action: analysis.suggestedAction, taskCreated: false });
    }
  });

  return c.json({ tasksCreated, skipped, emails: results });
});

// Get scan history
app.get("/suggestions", (c) => {
  const rows = db
    .query(
      `SELECT * FROM email_items
       ORDER BY scanned_at DESC
       LIMIT 50`
    )
    .all();
  return c.json(rows);
});

export default app;
