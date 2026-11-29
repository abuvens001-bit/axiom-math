"use client";

import { useEffect, useMemo, useState } from "react";

type Tab = "overview" | "team" | "scripts" | "video" | "research" | "projects" | "archive" | "settings";
type ChatMessage = { role: "user" | "assistant"; content: string };
type Project = { id: string; title: string; type: string; updated: string; status: string };
const nav: { id: Tab; label: string; icon: string; group: string }[] = [
  { id: "overview", label: "Overview", icon: "⌂", group: "WORKSPACE" },
  { id: "team", label: "AI Team", icon: "✳", group: "WORKSPACE" },
  { id: "scripts", label: "Script Studio", icon: "▤", group: "CREATE" },
  { id: "video", label: "Video Studio", icon: "▷", group: "CREATE" },
  { id: "research", label: "Research Lab", icon: "⌕", group: "CREATE" },
  { id: "projects", label: "Projects", icon: "▦", group: "LIBRARY" },
  { id: "archive", label: "Archive", icon: "◷", group: "LIBRARY" },
  { id: "settings", label: "Settings", icon: "⚙", group: "SYSTEM" },
];

const starterProjects: Project[] = [
  { id: "p1", title: "The mystery of deep space", type: "YouTube Short", updated: "Today", status: "In progress" },
  { id: "p2", title: "7 technologies changing our world", type: "Long-form video", updated: "Yesterday", status: "Idea" },
];

export default function Home() {
  const [tab, setTab] = useState<Tab>("overview");
  const [provider, setProvider] = useState("openai");
  const [model, setModel] = useState("");
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [chatInput, setChatInput] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [projects, setProjects] = useState<Project[]>(starterProjects);
  const [scriptTopic, setScriptTopic] = useState("");
  const [scriptStyle, setScriptStyle] = useState("Curious documentary");
  const [scriptLength, setScriptLength] = useState("60-second Short");
  const [script, setScript] = useState("");
  const [videoTopic, setVideoTopic] = useState("");
  const [videoFormat, setVideoFormat] = useState("YouTube Short · 9:16");
  const [storyboard, setStoryboard] = useState("");
  const [researchTopic, setResearchTopic] = useState("");
  const [research, setResearch] = useState("");
  const [projectName, setProjectName] = useState("");
  const [mobileNav, setMobileNav] = useState(false);

  useEffect(() => {
    try {
      const savedProjects = localStorage.getItem("nexora-projects");
      const savedArchive = localStorage.getItem("nexora-archive");
      const savedScript = localStorage.getItem("nexora-script");
      if (savedProjects) setProjects(JSON.parse(savedProjects));
      if (savedScript) setScript(savedScript);
      if (savedArchive) setArchived(JSON.parse(savedArchive));
    } catch {}
  }, []);

  const [archived, setArchived] = useState<Project[]>([]);
  useEffect(() => { localStorage.setItem("nexora-projects", JSON.stringify(projects)); }, [projects]);
  useEffect(() => { localStorage.setItem("nexora-archive", JSON.stringify(archived)); }, [archived]);
  useEffect(() => { localStorage.setItem("nexora-script", script); }, [script]);

  const pageTitle = nav.find((n) => n.id === tab)?.label || "Overview";
  const projectCount = projects.length + archived.length;

  async function askAI(prompt: string, systemPrompt: string, target: "chat" | "script" | "video" | "research" = "chat") {
    if (!prompt.trim()) { setNotice("Add a topic or message first."); return; }
    setBusy(true); setNotice("");
    try {
      const response = await fetch("/api/chat", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ provider, model, prompt, messages: target === "chat" ? messages : [], systemPrompt }),
      });
      const data = await response.json();
      if (!response.ok) throw new Error(data.error || "AI request failed.");
      if (target === "chat") setMessages((old) => [...old, { role: "user", content: prompt }, { role: "assistant", content: data.text }]);
      if (target === "script") setScript(data.text);
      if (target === "video") setStoryboard(data.text);
      if (target === "research") setResearch(data.text);
      setNotice(`Ready · ${data.provider} · ${data.model || "AI"}`);
    } catch (error) {
      setNotice(error instanceof Error ? error.message : "Could not connect to AI.");
    } finally { setBusy(false); }
  }

  function addProject(title: string, type = "Content project") {
    const name = title.trim() || "Untitled NEXORA project";
    const item = { id: String(Date.now()), title: name, type, updated: "Just now", status: "In progress" };
    setProjects((old) => [item, ...old]);
    setProjectName("");
    setNotice("Project saved in this browser.");
  }

  function archiveProject(id: string) {
    const item = projects.find((p) => p.id === id);
    if (!item) return;
    setArchived((old) => [item, ...old]);
    setProjects((old) => old.filter((p) => p.id !== id));
  }

  const quickPrompts = useMemo(() => [
    "Give me 10 surprising science topics for a YouTube Short.",
    "Create a strong hook for a video about an unexplained historical mystery.",
    "Turn this idea into a clear 60-second documentary script.",
  ], []);

  return (
    <main className="app-shell">
      <aside className={`sidebar ${mobileNav ? "sidebar-open" : ""}`}>
        <div className="brand"><div className="brand-mark">N</div><div><b>NEXORA</b><span>AI STUDIO</span></div><button className="close-nav" onClick={() => setMobileNav(false)}>×</button></div>
        <div className="workspace-chip"><span className="online-dot" /> CREATOR WORKSPACE <span className="chevron">⌄</span></div>
        {["WORKSPACE", "CREATE", "LIBRARY", "SYSTEM"].map((group) => (
          <div className="nav-group" key={group}><div className="nav-label">{group}</div>
            {nav.filter((item) => item.group === group).map((item) => (
              <button key={item.id} className={`nav-item ${tab === item.id ? "active" : ""}`} onClick={() => { setTab(item.id); setMobileNav(false); }}>
                <span className="nav-icon">{item.icon}</span>{item.label}{item.id === "team" && <span className="nav-badge">3</span>}
              </button>
            ))}
          </div>
        ))}
        <div className="sidebar-bottom"><div className="avatar">NX</div><div className="profile"><b>NEXORA Creator</b><span>Personal workspace</span></div><span className="more">···</span></div>
      </aside>

      <section className="main-area">
        <header className="topbar"><button className="mobile-menu" onClick={() => setMobileNav(true)}>☰</button><div className="breadcrumbs">NEXORA <span>/</span> {pageTitle}</div><div className="top-actions"><span className="status-pill"><i /> Workspace ready</span><button className="icon-btn" title="Notifications">♧</button><div className="top-avatar">NX</div></div></header>
        <div className="content">
          <div className="page-heading"><div><div className="eyebrow">YOUR CREATIVE COMMAND CENTER</div><h1>{tab === "overview" ? "Make something remarkable." : pageTitle}</h1><p>{tab === "overview" ? "Research ideas, work with your AI team, and turn concepts into videos." : pageSubtitle(tab)}</p></div>{tab !== "settings" && <button className="primary-btn" onClick={() => { setTab("scripts"); setNotice(""); }}>＋ New project</button>}</div>
          {notice && <div className={`notice ${notice.includes("not connected") || notice.includes("failed") || notice.includes("Add ") ? "notice-warn" : ""}`}>{notice}<button onClick={() => setNotice("")}>×</button></div>}

          {tab === "overview" && <div className="dashboard">
            <div className="welcome-card"><div className="welcome-copy"><span className="tag tag-purple">NEXORA AI WORKSPACE</span><h2>One idea. A whole production team.</h2><p>Bring your ideas to life with AI-assisted research, scripts, storyboards, and video workflows — all in one place.</p><button className="light-btn" onClick={() => setTab("team")}>Meet your AI team <span>→</span></button></div><div className="orb-wrap"><div className="orb orb-one" /><div className="orb orb-two" /><div className="orb-core">N</div><div className="orbit-label orbit-a">IDEAS</div><div className="orbit-label orbit-b">CREATE</div><div className="orbit-label orbit-c">PUBLISH</div></div></div>
            <div className="stats-grid"><Stat label="Active projects" value={String(projects.length)} sub="Your current ideas" icon="▦" /><Stat label="Archived projects" value={String(archived.length)} sub="Saved for later" icon="◷" /><Stat label="AI teammates" value="03" sub="OpenAI · Claude · Gemini" icon="✳" /><Stat label="Production stages" value="05" sub="Idea to publish" icon="▷" /></div>
            <div className="section-row"><div><h3>Start creating</h3><p>Choose a tool and get moving.</p></div><span className="muted-link">YOUR TOOLKIT</span></div>
            <div className="tool-grid">
              <ToolCard icon="✳" title="AI Team" text="Chat with different AI models and develop ideas together." onClick={() => setTab("team")} tone="purple" />
              <ToolCard icon="▤" title="Script Studio" text="Write hooks, scripts, titles, and descriptions." onClick={() => setTab("scripts")} tone="blue" />
              <ToolCard icon="▷" title="Video Studio" text="Plan scenes, voiceovers, visuals, and editing." onClick={() => setTab("video")} tone="pink" />
              <ToolCard icon="⌕" title="Research Lab" text="Build research briefs and check claims before publishing." onClick={() => setTab("research")} tone="green" />
            </div>
            <div className="section-row"><div><h3>Recent projects</h3><p>Pick up where you left off.</p></div><button className="text-btn" onClick={() => setTab("projects")}>View all →</button></div>
            <ProjectList projects={projects.slice(0,3)} onArchive={archiveProject} />
          </div>}

          {tab === "team" && <div className="team-layout">
            <div className="chat-panel panel"><div className="panel-head"><div><h3>AI Team Chat</h3><p>Choose a model and work through your idea.</p></div><span className="live-tag"><i /> READY</span></div>
              <div className="model-picker"><label>AI MODEL</label><select value={provider} onChange={(e) => setProvider(e.target.value)}><option value="openai">OpenAI · GPT</option><option value="claude">Anthropic · Claude</option><option value="gemini">Google · Gemini</option></select><input value={model} onChange={(e) => setModel(e.target.value)} placeholder="Model name (optional)" /></div>
              <div className="chat-messages">{messages.length === 0 ? <div className="chat-empty"><div className="chat-spark">✳</div><h3>What are we creating today?</h3><p>Your AI teammate can brainstorm, plan, write, and refine content for NEXORA.</p><div className="prompt-chips">{quickPrompts.map((p) => <button key={p} onClick={() => setChatInput(p)}>{p}</button>)}</div></div> : messages.map((m, i) => <div key={i} className={`message ${m.role}`}><div className="message-avatar">{m.role === "assistant" ? "AI" : "NX"}</div><div><div className="message-role">{m.role === "assistant" ? provider.toUpperCase() : "YOU"}</div><div className="message-text">{m.content}</div></div></div>)}</div>
              <div className="chat-compose"><textarea value={chatInput} onChange={(e) => setChatInput(e.target.value)} onKeyDown={(e) => { if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); const p=chatInput; setChatInput(""); void askAI(p, "You are a creative strategist and producer for NEXORA, a channel about science, technology, history and mysteries. Be accurate, engaging and practical."); } }} placeholder="Message your AI teammate…" /><div className="compose-foot"><span>Enter to send · Shift + Enter for new line</span><button className="send-btn" disabled={busy} onClick={() => { const p=chatInput; setChatInput(""); void askAI(p, "You are a creative strategist and producer for NEXORA, a channel about science, technology, history and mysteries. Be accurate, engaging and practical."); }}>{busy ? "Working…" : "Send ↑"}</button></div></div>
            </div>
            <div className="team-side"><div className="panel team-roster"><div className="panel-head"><div><h3>Your AI teammates</h3><p>Switch models at any time.</p></div></div><TeamMate initials="G" name="GPT" company="OpenAI" desc="Ideas, structure, writing" tone="purple" onClick={() => setProvider("openai")} /><TeamMate initials="C" name="Claude" company="Anthropic" desc="Long-form thinking, editing" tone="orange" onClick={() => setProvider("claude")} /><TeamMate initials="✦" name="Gemini" company="Google" desc="Research support, variations" tone="blue" onClick={() => setProvider("gemini")} /></div><div className="panel tip-panel"><span className="tip-icon">✧</span><h3>Producer tip</h3><p>Ask one model to draft a script, then switch models and ask for a critique. Compare the ideas before publishing.</p></div></div>
          </div>}

          {tab === "scripts" && <div className="studio-grid"><div className="panel form-panel"><div className="panel-head"><div><h3>Script generator</h3><p>Turn a topic into a ready-to-edit draft.</p></div><span className="tag tag-purple">AI POWERED</span></div><label>VIDEO TOPIC</label><textarea className="field topic-field" value={scriptTopic} onChange={(e) => setScriptTopic(e.target.value)} placeholder="Example: What happens if the Sun suddenly disappears?" /><div className="two-fields"><div><label>FORMAT</label><select className="field" value={scriptLength} onChange={(e) => setScriptLength(e.target.value)}><option>60-second Short</option><option>90-second Short</option><option>5-minute video</option><option>10-minute documentary</option></select></div><div><label>STYLE</label><select className="field" value={scriptStyle} onChange={(e) => setScriptStyle(e.target.value)}><option>Curious documentary</option><option>Mysterious and cinematic</option><option>Fast-paced educational</option><option>Calm and thoughtful</option></select></div></div><div className="model-inline"><label>MODEL</label><select className="field" value={provider} onChange={(e) => setProvider(e.target.value)}><option value="openai">OpenAI · GPT</option><option value="claude">Anthropic · Claude</option><option value="gemini">Google · Gemini</option></select></div><button className="primary-btn wide" disabled={busy} onClick={() => void askAI(`Write a ${scriptLength} YouTube script for NEXORA about: ${scriptTopic}. Style: ${scriptStyle}. Include a strong opening hook, clear narration, visual suggestions in brackets, and a natural ending. Keep claims cautious and mark anything that needs fact-checking.`, "You are an expert YouTube scriptwriter for NEXORA. Write natural, engaging narration. Avoid fake facts and sensational claims.")}>{busy ? "Writing…" : "✦ Generate script"}</button></div><div className="panel editor-panel"><div className="panel-head"><div><h3>Script editor</h3><p>Edit anything before moving to production.</p></div><button className="small-btn" onClick={() => { navigator.clipboard?.writeText(script); setNotice("Script copied."); }}>Copy text</button></div><textarea className="editor-area" value={script} onChange={(e) => setScript(e.target.value)} placeholder="Your script will appear here. You can also write or paste your own draft…" /><div className="editor-foot"><span>{script.trim() ? script.trim().split(/\s+/).length : 0} words</span><button className="text-btn" onClick={() => { if (!script.trim()) return; addProject(scriptTopic || "New script", "Script"); setTab("projects"); }}>Save as project →</button></div></div></div>}

          {tab === "video" && <div className="video-page"><div className="panel video-brief"><div className="panel-head"><div><h3>Video production brief</h3><p>Plan the video before generating or editing assets.</p></div><span className="tag tag-pink">VIDEO WORKFLOW</span></div><label>VIDEO IDEA</label><textarea className="field topic-field" value={videoTopic} onChange={(e) => setVideoTopic(e.target.value)} placeholder="Describe the video you want to make…" /><label>FORMAT</label><select className="field" value={videoFormat} onChange={(e) => setVideoFormat(e.target.value)}><option>YouTube Short · 9:16</option><option>YouTube video · 16:9</option><option>Instagram Reel · 9:16</option></select><button className="primary-btn wide" disabled={busy} onClick={() => void askAI(`Create a production-ready storyboard for: ${videoTopic}. Format: ${videoFormat}. Give 6-8 scenes with timestamps, visual direction, narration, on-screen text, and sound design. Finish with a thumbnail concept and editing checklist.`, "You are a video producer for NEXORA. Create practical storyboards with clear visuals, concise narration, and accurate claims.", "video")}>{busy ? "Planning…" : "✦ Build storyboard"}</button></div>
            <div className="panel storyboard-panel"><div className="panel-head"><div><h3>Storyboard & production plan</h3><p>Your scene-by-scene production guide.</p></div><button className="small-btn" onClick={() => { navigator.clipboard?.writeText(storyboard); setNotice("Storyboard copied."); }}>Copy</button></div><textarea className="editor-area" value={storyboard} onChange={(e) => setStoryboard(e.target.value)} placeholder="Your storyboard will appear here. Generate it with AI, then edit it…" /></div>
            <div className="panel production-panel"><div className="panel-head"><div><h3>Production toolkit</h3><p>Move from plan to finished video.</p></div></div><div className="pipeline">{[{n:"01",t:"Script",d:"Narration and hook"},{n:"02",t:"Visuals",d:"Images and video clips"},{n:"03",t:"Voiceover",d:"Narration and audio"},{n:"04",t:"Editing",d:"Cuts, music and subtitles"},{n:"05",t:"Publish",d:"Title, description, thumbnail"}].map((x)=><div className="pipeline-step" key={x.n}><span>{x.n}</span><div><b>{x.t}</b><small>{x.d}</small></div><i>○</i></div>)}</div><div className="external-tools"><a href="https://runwayml.com/" target="_blank" rel="noreferrer">Runway ↗</a><a href="https://www.heygen.com/" target="_blank" rel="noreferrer">HeyGen ↗</a><a href="https://fal.ai/" target="_blank" rel="noreferrer">fal.ai ↗</a><a href="https://www.descript.com/" target="_blank" rel="noreferrer">Descript ↗</a></div><p className="fine-print">These are external production tools. This workspace prepares scripts and production plans; video rendering is completed in the connected provider/editor.</p></div>
          </div>}

          {tab === "research" && <div className="research-layout"><div className="panel research-form"><div className="panel-head"><div><h3>Research brief</h3><p>Explore a topic and identify what needs verification.</p></div><span className="tag tag-green">RESEARCH LAB</span></div><label>TOPIC OR QUESTION</label><textarea className="field topic-field" value={researchTopic} onChange={(e) => setResearchTopic(e.target.value)} placeholder="What should we investigate?" /><button className="primary-btn wide" disabled={busy} onClick={() => void askAI(`Prepare a research brief for a NEXORA video about: ${researchTopic}. Include: key background, established facts, disputed or uncertain points, claims that need primary-source verification, useful search phrases, and a balanced video angle. Do not invent sources or pretend you browsed the web.`, "You are a careful research assistant. Separate established facts from hypotheses. Never fabricate citations or claim live web research if you did not perform it.", "research")}>{busy ? "Researching…" : "⌕ Create research brief"}</button></div><div className="panel research-output"><div className="panel-head"><div><h3>Research notes</h3><p>Keep facts and open questions together.</p></div><button className="small-btn" onClick={() => { navigator.clipboard?.writeText(research); setNotice("Research notes copied."); }}>Copy</button></div><textarea className="editor-area" value={research} onChange={(e) => setResearch(e.target.value)} placeholder="Your research brief will appear here…" /></div></div>}

          {tab === "projects" && <div className="panel projects-panel"><div className="panel-head"><div><h3>All projects</h3><p>Your ideas, scripts, and video plans saved in this browser.</p></div><div className="add-project"><input value={projectName} onChange={(e) => setProjectName(e.target.value)} placeholder="New project name…" /><button className="primary-btn" onClick={() => addProject(projectName)}>＋ Add</button></div></div><ProjectList projects={projects} onArchive={archiveProject} empty="No active projects yet. Create one from Script Studio or add a project above." /></div>}

          {tab === "archive" && <div className="panel projects-panel"><div className="panel-head"><div><h3>Archive</h3><p>Projects you have moved out of your active workspace.</p></div></div><ProjectList projects={archived} onArchive={() => {}} empty="Your archive is empty." archived /></div>}

          {tab === "settings" && <div className="settings-grid"><div className="panel settings-card"><div className="panel-head"><div><h3>Connect AI providers</h3><p>Secure server-side setup for your AI models.</p></div><span className="tag tag-green">API SETUP</span></div><div className="provider-row"><b>OpenAI</b><span>OPENAI_API_KEY · OPENAI_MODEL</span></div><div className="provider-row"><b>Anthropic Claude</b><span>ANTHROPIC_API_KEY · ANTHROPIC_MODEL</span></div><div className="provider-row"><b>Google Gemini</b><span>GEMINI_API_KEY · GEMINI_MODEL</span></div><div className="security-note"><b>🔒 Keep API keys private</b><p>Add keys in your hosting provider's Environment Variables. Never paste them into chat, the browser, or GitHub files. The app's API route keeps keys on the server.</p></div><div className="setup-steps"><b>Setup steps</b><ol><li>Deploy this folder as a Next.js app (Vercel works well).</li><li>Set the API key and model variables in project settings.</li><li>Redeploy, then select a provider in AI Team.</li></ol></div></div><div className="panel settings-card"><div className="panel-head"><div><h3>Workspace information</h3><p>Current project configuration.</p></div></div><div className="setting-line"><span>Workspace</span><b>NEXORA AI STUDIO</b></div><div className="setting-line"><span>Channel</span><b>NEXORA</b></div><div className="setting-line"><span>Primary topics</span><b>Science · Tech · History · Mysteries</b></div><div className="setting-line"><span>Data storage</span><b>Browser local storage</b></div><div className="security-note"><b>About this first version</b><p>Projects and drafts are saved in this browser. AI chat uses server-side API keys. Video generation and live web search are prepared as workflows, not yet directly connected to provider APIs.</p></div></div></div>}
          <footer className="footer"><span>© 2026 NEXORA AI STUDIO</span><span>CREATE WITH CURIOSITY <b>✦</b></span></footer>
        </div>
      </section>
    </main>
  );
}

function pageSubtitle(tab: Tab) {
  const copy: Record<Tab,string> = {
    overview:"Your creative workspace, from the first idea to the final upload.",
    team:"A small team of AI models to brainstorm, write, and improve ideas.",
    scripts:"Write and refine scripts for Shorts and long-form videos.",
    video:"Turn your script into a scene-by-scene production plan.",
    research:"Organize facts, open questions, and research tasks before publishing.",
    projects:"Keep all your content projects organized.",
    archive:"Your completed and parked ideas.",
    settings:"Connect AI providers and manage your workspace setup.",
  };
  return copy[tab];
}

function Stat({label,value,sub,icon}:{label:string;value:string;sub:string;icon:string}) {
  return <div className="stat-card"><div className="stat-top"><span>{label}</span><i>{icon}</i></div><strong>{value}</strong><small>{sub}</small></div>;
}
function ToolCard({icon,title,text,onClick,tone}:{icon:string;title:string;text:string;onClick:()=>void;tone:string}) {
  return <button className="tool-card" onClick={onClick}><span className={`tool-icon ${tone}`}>{icon}</span><b>{title}</b><p>{text}</p><span className="tool-arrow">Open tool →</span></button>;
}
function TeamMate({initials,name,company,desc,tone,onClick}:{initials:string;name:string;company:string;desc:string;tone:string;onClick:()=>void}) {
  return <button className="teammate" onClick={onClick}><span className={`mate-avatar ${tone}`}>{initials}</span><span className="mate-copy"><b>{name}</b><small>{company} · {desc}</small></span><span className="mate-arrow">→</span></button>;
}
function ProjectList({projects,onArchive,empty,archived}:{projects:Project[];onArchive:(id:string)=>void;empty?:string;archived?:boolean}) {
  if (!projects.length) return <div className="empty-state">{empty || "No projects yet."}</div>;
  return <div className="project-list">{projects.map((p)=><div className="project-row" key={p.id}><div className="project-icon">▤</div><div className="project-main"><b>{p.title}</b><small>{p.type} · {p.updated}</small></div><span className="project-status">{p.status}</span>{!archived && <button className="small-btn" onClick={()=>onArchive(p.id)}>Archive</button>}</div>)}</div>;
}
