import Anthropic from "@anthropic-ai/sdk";

const client = new Anthropic();

function extractText(message: Anthropic.Message): string {
  const block = message.content.find((b): b is Anthropic.TextBlock => b.type === "text");
  let text = block?.text ?? "";
  // Strip markdown code fences if present
  text = text.replace(/^```(?:json)?\s*\n?/i, "").replace(/\n?```\s*$/i, "").trim();
  return text;
}

export interface SplitResult {
  subtasks: { title: string; estimatedMinutes: number }[];
}

export async function splitTask(
  title: string,
  notes?: string
): Promise<SplitResult> {
  const message = await client.messages.create({
    model: "claude-sonnet-4-5-20250929",
    max_tokens: 1024,
    messages: [
      {
        role: "user",
        content: `You help people with ADHD break tasks into small, actionable steps. Each step should take 5-25 minutes and be concrete enough to start immediately.

Break this task into subtasks:
Title: ${title}
${notes ? `Notes: ${notes}` : ""}

Respond with JSON only, no markdown:
{"subtasks": [{"title": "...", "estimatedMinutes": N}, ...]}`,
      },
    ],
  });

  const text = extractText(message);
  return JSON.parse(text);
}

export interface BrainDumpResult {
  tasks: { title: string; notes?: string; priority: number; estimatedMinutes: number; deadline?: string }[];
}

export async function organizeBrainDump(
  rawText: string
): Promise<BrainDumpResult> {
  const message = await client.messages.create({
    model: "claude-sonnet-4-5-20250929",
    max_tokens: 2048,
    messages: [
      {
        role: "user",
        content: `You help people with ADHD organize their thoughts into actionable tasks.

Rules:
- Extract every actionable item from the text
- Each task should be specific and concrete
- Assign priority: 1=urgent, 2=high, 3=medium, 4=low
- Estimate minutes for each (5-60 min range)
- If something is vague, make it concrete
- Keep task titles short (under 60 chars)
- Add notes when there's useful context (phone numbers, names, details, deadlines mentioned in the dump). Keep notes brief. Omit notes if the title says it all.
- If a deadline is mentioned or implied (e.g. "by Friday", "before the meeting tomorrow", "due next week"), include it as an ISO 8601 date string. Today is ${new Date().toISOString().split("T")[0]}. Omit deadline if none is mentioned.

Brain dump:
${rawText}

Respond with JSON only, no markdown:
{"tasks": [{"title": "...", "notes": "..." or null, "priority": N, "estimatedMinutes": N, "deadline": "YYYY-MM-DD" or null}, ...]}`,
      },
    ],
  });

  const text = extractText(message);
  return JSON.parse(text);
}

export interface EmailAnalysis {
  summary: string;
  priority: number;
  suggestedAction: string;
  needsResponse: boolean;
}

export async function analyzeEmails(
  emails: { subject: string; sender: string; snippet: string }[]
): Promise<EmailAnalysis[]> {
  const message = await client.messages.create({
    model: "claude-sonnet-4-5-20250929",
    max_tokens: 4096,
    messages: [
      {
        role: "user",
        content: `You help people with ADHD manage their email. Analyze these emails and determine what needs attention.

For each email, provide:
- summary: 1-sentence plain English summary
- priority: 1=urgent/respond now, 2=important/respond today, 3=can wait, 4=low priority/FYI
- suggestedAction: what the user should do (e.g. "Reply confirming Tuesday works", "No action needed", "Schedule dentist appointment")
- needsResponse: true if the sender is expecting a reply

Emails:
${JSON.stringify(emails, null, 2)}

Respond with JSON only, no markdown:
[{"summary": "...", "priority": N, "suggestedAction": "...", "needsResponse": true/false}, ...]`,
      },
    ],
  });

  const text = extractText(message);
  return JSON.parse(text);
}
