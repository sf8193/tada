import { Hono } from "hono";
import { cors } from "hono/cors";
import tasks from "./routes/tasks";
import email from "./routes/email";
import calls from "./routes/calls";

const app = new Hono();

app.use("*", cors());

app.route("/api/tasks", tasks);
app.route("/api/email", email);
app.route("/api/calls", calls);

app.get("/", (c) => c.json({ name: "FocusDo API", status: "ok" }));

export default {
  port: 3000,
  fetch: app.fetch,
};
