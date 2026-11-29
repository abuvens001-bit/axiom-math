import { NextRequest, NextResponse } from "next/server";

type Message = { role: "user" | "assistant"; content: string };
type Provider = "openai" | "claude" | "gemini";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const provider = String(body.provider || "openai") as Provider;
    const prompt = String(body.prompt || "").trim();
    const systemPrompt = String(body.systemPrompt || "You are a helpful creative producer for the NEXORA science, technology, history and mystery channel.");
    const messages = (Array.isArray(body.messages) ? body.messages : []) as Message[];
    const model = String(body.model || "").trim();

    if (!prompt && messages.length === 0) {
      return NextResponse.json({ error: "Write a message first." }, { status: 400 });
    }

    const history = messages.slice(-16).map((m) => ({
      role: m.role === "assistant" ? "assistant" as const : "user" as const,
      content: String(m.content || "").slice(0, 12000),
    }));
    if (prompt) history.push({ role: "user", content: prompt });

    if (provider === "openai") {
      const key = process.env.OPENAI_API_KEY;
      if (!key) return NextResponse.json({ error: "OpenAI is not connected yet. Add OPENAI_API_KEY to your server environment variables." }, { status: 503 });
      const response = await fetch("https://api.openai.com/v1/chat/completions", {
        method: "POST",
        headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          model: model || process.env.OPENAI_MODEL || "gpt-4.1-mini",
          messages: [{ role: "system", content: systemPrompt }, ...history],
          temperature: 0.7,
        }),
      });
      const data = await response.json();
      if (!response.ok) return NextResponse.json({ error: data.error?.message || "OpenAI request failed." }, { status: response.status });
      return NextResponse.json({ text: data.choices?.[0]?.message?.content || "No text returned.", provider, model: data.model });
    }

    if (provider === "claude") {
      const key = process.env.ANTHROPIC_API_KEY;
      if (!key) return NextResponse.json({ error: "Claude is not connected yet. Add ANTHROPIC_API_KEY to your server environment variables." }, { status: 503 });
      const response = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: { "x-api-key": key, "anthropic-version": "2023-06-01", "Content-Type": "application/json" },
        body: JSON.stringify({
          model: model || process.env.ANTHROPIC_MODEL || "claude-3-5-haiku-latest",
          max_tokens: 1800,
          system: systemPrompt,
          messages: history.map((m) => ({ role: m.role === "assistant" ? "assistant" : "user", content: m.content })),
        }),
      });
      const data = await response.json();
      if (!response.ok) return NextResponse.json({ error: data.error?.message || "Claude request failed." }, { status: response.status });
      const text = (data.content || []).filter((part: { type: string }) => part.type === "text").map((part: { text: string }) => part.text).join("\n");
      return NextResponse.json({ text: text || "No text returned.", provider, model: data.model });
    }

    if (provider === "gemini") {
      const key = process.env.GEMINI_API_KEY;
      if (!key) return NextResponse.json({ error: "Gemini is not connected yet. Add GEMINI_API_KEY to your server environment variables." }, { status: 503 });
      const chosenModel = model || process.env.GEMINI_MODEL || "gemini-2.0-flash";
      const response = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(chosenModel)}:generateContent`, {
        method: "POST",
        headers: { "x-goog-api-key": key, "Content-Type": "application/json" },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: systemPrompt }] },
          contents: history.map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }] })),
          generationConfig: { temperature: 0.7, maxOutputTokens: 1800 },
        }),
      });
      const data = await response.json();
      if (!response.ok) return NextResponse.json({ error: data.error?.message || "Gemini request failed." }, { status: response.status });
      const text = (data.candidates?.[0]?.content?.parts || []).map((part: { text?: string }) => part.text || "").join("\n");
      return NextResponse.json({ text: text || "No text returned.", provider, model: chosenModel });
    }

    return NextResponse.json({ error: "Unknown AI provider." }, { status: 400 });
  } catch {
    return NextResponse.json({ error: "Something went wrong while contacting the AI provider." }, { status: 500 });
  }
}
