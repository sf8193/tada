import { Hono } from "hono";
import { v4 as uuid } from "uuid";
import db from "../db";
import { splitTask, organizeBrainDump } from "../services/claude";

const app = new Hono();

function formatTask(row: any) {
  if (!row) return row;
  return { ...row, is_done: row.is_done === 1 };
}

// List tasks
app.get("/", (c) => {
  const filter = c.req.query("filter") || "active";
  let rows;
  if (filter === "done") {
    rows = db.query("SELECT * FROM tasks WHERE is_done = 1 ORDER BY completed_at DESC").all();
  } else if (filter === "waiting") {
    rows = db.query("SELECT * FROM tasks WHERE is_done = 0 AND waiting_on IS NOT NULL ORDER BY priority ASC, created_at ASC").all();
  } else if (filter === "all") {
    rows = db.query("SELECT * FROM tasks WHERE is_done = 0 ORDER BY priority ASC, created_at DESC").all();
  } else {
    // active (default)
    rows = db.query(`SELECT * FROM tasks WHERE is_done = 0 AND waiting_on IS NULL ORDER BY
      CASE WHEN deadline IS NOT NULL AND deadline < datetime('now') THEN 0 ELSE 1 END ASC,
      priority ASC,
      CASE WHEN deadline IS NOT NULL THEN deadline ELSE '9999-12-31' END ASC,
      COALESCE(estimated_minutes, 999) ASC,
      created_at ASC`).all();
  }
  return c.json(rows.map(formatTask));
});

// Get single task
app.get("/:id", (c) => {
  const row = db.query("SELECT * FROM tasks WHERE id = ?").get(c.req.param("id"));
  if (!row) return c.json({ error: "Not found" }, 404);
  return c.json(formatTask(row));
});

// Create task
app.post("/", async (c) => {
  const body = await c.req.json();
  const id = uuid();
  db.run(
    `INSERT INTO tasks (id, title, notes, priority, parent_id, source, estimated_minutes, deadline, energy_level, waiting_on, recurrence)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [id, body.title, body.notes || null, body.priority || 3, body.parentId || null, body.source || "manual", body.estimatedMinutes || null, body.deadline || null, body.energyLevel || null, body.waitingOn || null, body.recurrence || null]
  );
  const task = db.query("SELECT * FROM tasks WHERE id = ?").get(id);
  return c.json(formatTask(task), 201);
});

// Update task
app.patch("/:id", async (c) => {
  const id = c.req.param("id");
  const body = await c.req.json();

  const existing = db.query("SELECT * FROM tasks WHERE id = ?").get(id);
  if (!existing) return c.json({ error: "Not found" }, 404);

  if (body.isDone !== undefined) {
    db.run(
      "UPDATE tasks SET is_done = ?, completed_at = ? WHERE id = ?",
      [body.isDone ? 1 : 0, body.isDone ? new Date().toISOString() : null, id]
    );
    // If completing a recurring task, create the next one
    if (body.isDone) {
      const cur = existing as any;
      if (cur.recurrence) {
        const nextId = uuid();
        let nextDeadline: string | null = null;
        if (cur.deadline) {
          const d = new Date(cur.deadline);
          if (cur.recurrence === "daily") d.setDate(d.getDate() + 1);
          else if (cur.recurrence === "weekly") d.setDate(d.getDate() + 7);
          else if (cur.recurrence === "monthly") d.setMonth(d.getMonth() + 1);
          nextDeadline = d.toISOString();
        }
        db.run(
          `INSERT INTO tasks (id, title, notes, priority, source, estimated_minutes, deadline, energy_level, recurrence)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          [nextId, cur.title, cur.notes, cur.priority, cur.source, cur.estimated_minutes, nextDeadline, cur.energy_level, cur.recurrence]
        );
      }
    }
  }
  if (body.title !== undefined) {
    db.run("UPDATE tasks SET title = ? WHERE id = ?", [body.title, id]);
  }
  if (body.notes !== undefined) {
    db.run("UPDATE tasks SET notes = ? WHERE id = ?", [body.notes, id]);
  }
  if (body.priority !== undefined) {
    db.run("UPDATE tasks SET priority = ? WHERE id = ?", [body.priority, id]);
  }
  if (body.deadline !== undefined) {
    db.run("UPDATE tasks SET deadline = ? WHERE id = ?", [body.deadline, id]);
  }
  if (body.energyLevel !== undefined) {
    db.run("UPDATE tasks SET energy_level = ? WHERE id = ?", [body.energyLevel, id]);
  }
  if (body.waitingOn !== undefined) {
    db.run("UPDATE tasks SET waiting_on = ? WHERE id = ?", [body.waitingOn || null, id]);
  }
  if (body.recurrence !== undefined) {
    db.run("UPDATE tasks SET recurrence = ? WHERE id = ?", [body.recurrence || null, id]);
  }

  const updated = db.query("SELECT * FROM tasks WHERE id = ?").get(id);
  return c.json(formatTask(updated));
});

// Delete task
app.delete("/:id", (c) => {
  const id = c.req.param("id");
  const existing = db.query("SELECT * FROM tasks WHERE id = ?").get(id);
  if (!existing) return c.json({ error: "Not found" }, 404);
  db.run("DELETE FROM tasks WHERE id = ?", [id]);
  return c.json({ ok: true });
});

// Split task into subtasks via Claude
app.post("/:id/split", async (c) => {
  const id = c.req.param("id");
  const task = db.query("SELECT * FROM tasks WHERE id = ?").get(id) as { title: string; notes: string | null; priority: number } | null;
  if (!task) return c.json({ error: "Not found" }, 404);

  const result = await splitTask(task.title, task.notes || undefined);

  const subtasks = result.subtasks.map((st) => {
    const subId = uuid();
    db.run(
      `INSERT INTO tasks (id, title, priority, parent_id, source, estimated_minutes)
       VALUES (?, ?, ?, ?, 'claude', ?)`,
      [subId, st.title, task.priority || 3, id, st.estimatedMinutes]
    );
    return formatTask(db.query("SELECT * FROM tasks WHERE id = ?").get(subId));
  });

  // Mark parent task as done so subtasks take over
  db.run("UPDATE tasks SET is_done = 1, completed_at = ? WHERE id = ?", [new Date().toISOString(), id]);

  return c.json({ subtasks });
});

// Brain dump - Claude organizes raw text into tasks
app.post("/brain-dump", async (c) => {
  const { text } = await c.req.json();
  if (!text) return c.json({ error: "text is required" }, 400);

  const result = await organizeBrainDump(text);

  const created = result.tasks.map((t) => {
    const id = uuid();
    db.run(
      `INSERT INTO tasks (id, title, notes, priority, source, estimated_minutes, deadline)
       VALUES (?, ?, ?, ?, 'claude', ?, ?)`,
      [id, t.title, t.notes || null, t.priority, t.estimatedMinutes, t.deadline || null]
    );
    return formatTask(db.query("SELECT * FROM tasks WHERE id = ?").get(id));
  });

  return c.json({ tasks: created });
});

export default app;
