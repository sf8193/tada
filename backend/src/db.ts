import { Database } from "bun:sqlite";
import { join } from "path";

const DB_PATH = join(import.meta.dir, "..", "focusdo.db");

const db = new Database(DB_PATH, { create: true });
db.exec("PRAGMA journal_mode = WAL");
db.exec("PRAGMA foreign_keys = ON");

db.exec(`
  CREATE TABLE IF NOT EXISTS tasks (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    notes TEXT,
    is_done INTEGER NOT NULL DEFAULT 0,
    priority INTEGER NOT NULL DEFAULT 3,
    parent_id TEXT,
    source TEXT NOT NULL DEFAULT 'manual',
    estimated_minutes INTEGER,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    completed_at TEXT,
    deadline TEXT,
    energy_level INTEGER,
    waiting_on TEXT,
    recurrence TEXT,
    FOREIGN KEY (parent_id) REFERENCES tasks(id) ON DELETE CASCADE
  )
`);

// Add columns to existing databases
for (const col of [
  "deadline TEXT",
  "energy_level INTEGER",
  "waiting_on TEXT",
  "recurrence TEXT",
]) {
  try { db.exec(`ALTER TABLE tasks ADD COLUMN ${col}`); } catch {}
}

db.exec(`
  CREATE TABLE IF NOT EXISTS email_items (
    id TEXT PRIMARY KEY,
    gmail_id TEXT NOT NULL UNIQUE,
    subject TEXT NOT NULL,
    sender TEXT NOT NULL,
    snippet TEXT,
    ai_summary TEXT,
    ai_priority INTEGER DEFAULT 3,
    ai_suggested_action TEXT,
    needs_response INTEGER DEFAULT 0,
    created_task_id TEXT,
    scanned_at TEXT NOT NULL DEFAULT (datetime('now')),
    FOREIGN KEY (created_task_id) REFERENCES tasks(id) ON DELETE SET NULL
  )
`);

db.exec(`
  CREATE TABLE IF NOT EXISTS gmail_tokens (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    access_token TEXT NOT NULL,
    refresh_token TEXT NOT NULL,
    expiry_date INTEGER NOT NULL
  )
`);

// Helpers

function formatTask(row: any) {
  if (!row) return null;
  return { ...row, is_done: row.is_done === 1 };
}

export function getTask(id: string) {
  return formatTask(db.query("SELECT * FROM tasks WHERE id = ?").get(id));
}

export function getAllTasks(query: string) {
  return (db.query(query).all() as any[]).map(formatTask);
}

export default db;
