import { Hono } from "hono";
import { initiateCall, getCallStatus } from "../services/vapi";

const app = new Hono();

// Initiate a phone call
app.post("/initiate", async (c) => {
  const body = await c.req.json();

  if (!body.phoneNumber || !body.task) {
    return c.json({ error: "phoneNumber and task are required" }, 400);
  }

  const result = await initiateCall({
    phoneNumber: body.phoneNumber,
    task: body.task,
    context: body.context,
  });

  return c.json(result, 201);
});

// Get call status
app.get("/:id/status", async (c) => {
  const callId = c.req.param("id");
  const status = await getCallStatus(callId);
  return c.json(status);
});

export default app;
