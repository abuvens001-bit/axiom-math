# NEXORA AI STUDIO

A Next.js workspace for the NEXORA YouTube channel: AI-assisted brainstorming, script writing, research briefs, storyboards, and video production planning.

## Included in this first build

- AI Team chat with OpenAI, Anthropic Claude, and Google Gemini provider selection.
- Script Studio for Shorts and long-form video drafts.
- Video Studio for scene-by-scene storyboards, narration, visual direction, and a production checklist.
- Research Lab that separates established information from uncertain claims and verification tasks.
- Projects and Archive saved in the current browser.
- Responsive dark interface for desktop and mobile.
- Server-side API routes. API keys are never stored in browser local storage or committed to this repository.

## Run locally

1. Install Node.js 20.9 or newer.
2. Open this folder in a terminal.
3. Run `npm install`.
4. Copy `.env.example` to `.env.local`.
5. Add the provider API keys and model names to `.env.local`.
6. Run `npm run dev` and open http://localhost:3000.

## Environment variables

- `OPENAI_API_KEY`, optional `OPENAI_MODEL`
- `ANTHROPIC_API_KEY`, optional `ANTHROPIC_MODEL`
- `GEMINI_API_KEY`, optional `GEMINI_MODEL`

Keep all real keys in local environment variables or your hosting provider's encrypted Environment Variables. Never put real keys in source files, GitHub commits, or chat messages.

## Deploy

Deploy this folder as a Next.js project on a host such as Vercel. Set the Root Directory to `nexora-ai-studio` if deploying from the parent repository, then add the environment variables in the hosting dashboard and redeploy.

## Current limitations

- AI chat becomes active when at least one provider API key is configured.
- Research briefs are AI-assisted prompts, not live web search; verify facts against primary sources before publishing.
- Video Studio creates production plans and links to external tools (Runway, HeyGen, fal.ai, Descript). Direct video rendering APIs and cloud asset storage are not connected in this first build.
- Projects and drafts are currently stored in this browser only. A database and user accounts are future work.
