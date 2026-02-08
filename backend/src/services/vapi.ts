const VAPI_BASE = "https://api.vapi.ai";

function headers() {
  return {
    Authorization: `Bearer ${process.env.VAPI_API_KEY}`,
    "Content-Type": "application/json",
  };
}

export interface CallRequest {
  phoneNumber: string;
  task: string; // e.g. "Reschedule dentist appointment to next Thursday"
  context?: string; // additional context for the AI
}

export interface CallResponse {
  id: string;
  status: string;
}

export async function initiateCall(req: CallRequest): Promise<CallResponse> {
  const res = await fetch(`${VAPI_BASE}/call/phone`, {
    method: "POST",
    headers: headers(),
    body: JSON.stringify({
      phoneNumberId: process.env.VAPI_PHONE_NUMBER_ID,
      customer: {
        number: req.phoneNumber,
      },
      assistant: {
        firstMessage: `Hi, I'm calling on behalf of my client. ${req.task}`,
        model: {
          provider: "anthropic",
          model: "claude-sonnet-4-5-20250929",
          messages: [
            {
              role: "system",
              content: `You are a helpful phone assistant making a call on behalf of someone. Your task: ${req.task}. ${req.context ? `Additional context: ${req.context}` : ""} Be polite, concise, and professional. Confirm details before ending the call.`,
            },
          ],
        },
        voice: {
          provider: "11labs",
          voiceId: "21m00Tcm4TlvDq8ikWAM", // default natural voice
        },
      },
    }),
  });

  if (!res.ok) {
    const error = await res.text();
    throw new Error(`Vapi API error: ${res.status} ${error}`);
  }

  const data = (await res.json()) as { id: string; status: string };
  return { id: data.id, status: data.status };
}

export async function getCallStatus(callId: string): Promise<{ id: string; status: string; transcript?: string }> {
  const res = await fetch(`${VAPI_BASE}/call/${callId}`, {
    headers: headers(),
  });

  if (!res.ok) {
    throw new Error(`Vapi API error: ${res.status}`);
  }

  const data = (await res.json()) as { id: string; status: string; transcript?: string };
  return data;
}
