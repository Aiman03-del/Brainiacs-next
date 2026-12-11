import type { Metadata } from "next";
import Link from "next/link";
import type { LucideIcon } from "lucide-react";
import {
  Activity, ArrowRight, BarChart3, Bell, Bot, Check, CheckCheck,
  LayoutDashboard, ListChecks, LogIn, MessageSquare, Play, Sparkles,
  Timer, UsersRound, Zap,
} from "lucide-react";
import LandingProductPreview from "@/components/public/LandingProductPreview";
import { CountUp, Reveal, Tilt } from "@/components/public/HomeAnimations";
import { createClient } from "@/lib/supabase/server";

export const metadata: Metadata = {
  title: "Think Faster. Build Smarter.",
  description:
    "Brainiacs is the AI-powered workspace for small teams: tasks, real-time chat, and a daily AI summary — set up in about 2 minutes.",
};

const features: { title: string; description: string; icon: LucideIcon }[] = [
  { title: "Team communication", description: "Keep conversations close to the projects and decisions they move forward.", icon: MessageSquare },
  { title: "AI workspace summary", description: "One tap turns boards, tasks, and messages into a short English brief: what needs attention first, and the next best step.", icon: Bot },
  { title: "Task management", description: "Make progress visible with flexible Kanban boards, clear ownership, and milestones.", icon: ListChecks },
  { title: "Clear notifications", description: "Plain English alerts that tell you what changed — no noise, no hunting through threads.", icon: Bell },
  { title: "Activity & leaderboard", description: "See who moved what, celebrate momentum, and keep the whole team in sync.", icon: Activity },
  { title: "Fast on mobile", description: "Boards, chat, and tasks that work fast on your phone, not just your desk.", icon: Zap },
];

const workflow = [
  { title: "Set up in about 2 minutes", description: "Create a board, add a task, invite your team, send a message. A short checklist guides you, step by step.", icon: UsersRound },
  { title: "Communicate with your team", description: "Keep project conversations and decisions in the right channel.", icon: MessageSquare },
  { title: "Organize tasks and work", description: "Turn plans into tasks and follow progress across your board.", icon: ListChecks },
  { title: "Start each day with an AI summary", description: "Open your dashboard and let AI brief you on what needs attention first.", icon: Bot },
];

const marqueeItems = ["Kanban boards", "Team chat", "AI summary", "Polls", "Leaderboard", "Activity feed", "Mobile-first", "2-minute setup", "Clear notifications", "Invites"];

const plans = [
  { name: "Free", price: "$0", period: "forever", note: "For small teams getting started.", points: ["Up to 3 boards", "Kanban, chat & polls", "Leaderboard & activity"], highlight: false },
  { name: "Pro", price: "$9", period: "per user / month", note: "For growing teams that need more room.", points: ["Unlimited boards", "AI assistant", "Larger file uploads"], highlight: true },
  { name: "Team", price: "$19", period: "per user / month", note: "For organizations that want more control.", points: ["Everything in Pro", "Advanced permissions", "Priority support"], highlight: false },
];

const avatars = [
  { initials: "SC", bg: "bg-[#f96d00]" },
  { initials: "AC", bg: "bg-[#2563eb]" },
  { initials: "MR", bg: "bg-[#047857]" },
  { initials: "JK", bg: "bg-[#7c3aed]" },
  { initials: "TP", bg: "bg-[#e11d48]" },
];

function AvatarStack({ dark = false }: { dark?: boolean }) {
  return (
    <span className="flex -space-x-2.5">
      {avatars.map((a) => (
        <span key={a.initials} className={`flex h-9 w-9 items-center justify-center rounded-full text-[11px] font-bold text-white ring-2 ${dark ? "ring-[#0b1220]" : "ring-[#fffdf8]"} ${a.bg}`}>
          {a.initials}
        </span>
      ))}
      <span className={`flex h-9 w-9 items-center justify-center rounded-full bg-[#12233f] text-[11px] font-bold text-[#f4f1ea] ring-2 ${dark ? "ring-[#0b1220]" : "ring-[#fffdf8]"}`}>+5</span>
    </span>
  );
}

export default async function HomePage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const entryHref = user ? "/dashboard" : "/signup";
  const entryLabel = user ? "Open Dashboard" : "Start Free";

  return (
    <div className="overflow-x-clip bg-[#0b1220] text-[#f4f1ea]">
      {/* ================= HERO ================= */}
      <section className="relative overflow-hidden">
        <div aria-hidden className="dot-grid absolute inset-0 opacity-60" />
        <div aria-hidden className="animate-glow absolute -right-32 -top-32 h-[28rem] w-[28rem] rounded-full bg-[#f96d00]/25 blur-[110px]" />
        <div aria-hidden className="animate-glow-2 absolute -left-40 top-64 h-[24rem] w-[24rem] rounded-full bg-[#2563eb]/20 blur-[110px]" />
        <div aria-hidden className="absolute inset-x-0 bottom-0 h-40 bg-gradient-to-t from-[#0b1220] to-transparent" />

        <div className="relative mx-auto grid max-w-7xl items-center gap-14 px-4 pb-20 pt-14 sm:px-6 lg:grid-cols-[1.05fr_1fr] lg:px-8 lg:pb-28 lg:pt-20">
          <div>
            <p className="hero-word inline-flex items-center gap-2 rounded-full border border-[#f4f1ea]/20 bg-[#f4f1ea]/5 px-3.5 py-1.5 text-xs font-semibold uppercase tracking-wider" style={{ animationDelay: "0ms" }}>
              <span className="rounded bg-[#f96d00] px-1.5 py-0.5 text-[10px] font-bold text-white">NEW</span>
              AI Chat &amp; Smart Task Suggestions
            </p>
            <h1 className="mt-6 text-5xl font-extrabold leading-[1.02] tracking-tight sm:text-6xl lg:text-7xl">
              <span className="hero-word" style={{ animationDelay: "100ms" }}>Think&nbsp;Faster.</span>
              <br />
              <span className="hero-word animate-gradient bg-gradient-to-r from-[#f4f1ea] via-[#ffb27a] to-[#f96d00] bg-clip-text text-transparent" style={{ animationDelay: "260ms" }}>
                Build&nbsp;Smarter.
              </span>
            </h1>
            <p className="hero-enter mt-6 max-w-xl text-base leading-7 text-[#f4f1ea]/75 sm:text-lg sm:leading-8" style={{ animationDelay: "420ms" }}>
              The AI-powered workspace for teams to manage tasks, collaborate in
              real time, and unlock insights — all in one place.
            </p>
            <div className="hero-enter mt-9 flex flex-col gap-3 sm:flex-row" style={{ animationDelay: "560ms" }}>
              <Link href={entryHref} className="group inline-flex min-h-13 items-center justify-center gap-2 rounded-xl bg-[#f96d00] px-7 py-3.5 text-sm font-bold text-white shadow-[0_12px_36px_-8px_rgba(249,109,0,.7)] transition-all duration-300 hover:-translate-y-0.5 hover:bg-[#ff7d1a] hover:shadow-[0_18px_44px_-8px_rgba(249,109,0,.85)] active:translate-y-0">
                {entryLabel}
                <ArrowRight aria-hidden className="h-4 w-4 transition-transform duration-300 group-hover:translate-x-1.5" />
              </Link>
              {user ? (
                <a href="#features" className="inline-flex items-center justify-center gap-2 rounded-xl border border-[#f4f1ea]/30 px-7 py-3.5 text-sm font-semibold transition-all duration-300 hover:-translate-y-0.5 hover:bg-[#f4f1ea]/10">
                  <Play aria-hidden className="h-4 w-4" /> Explore Features
                </a>
              ) : (
                <Link href="/login" className="inline-flex items-center justify-center gap-2 rounded-xl border border-[#f4f1ea]/30 px-7 py-3.5 text-sm font-semibold transition-all duration-300 hover:-translate-y-0.5 hover:bg-[#f4f1ea]/10">
                  <LogIn aria-hidden className="h-4 w-4" /> Sign In
                </Link>
              )}
            </div>
            <ul className="hero-enter mt-7 flex flex-wrap gap-x-5 gap-y-2 text-sm text-[#f4f1ea]/70" style={{ animationDelay: "700ms" }}>
              {["Free to start", "No credit card required", "Set up in about 2 minutes"].map((t) => (
                <li key={t} className="flex items-center gap-1.5">
                  <Check aria-hidden className="h-4 w-4 text-[#f96d00]" /> {t}
                </li>
              ))}
            </ul>
            <div className="hero-enter mt-8 flex items-center gap-4" style={{ animationDelay: "840ms" }}>
              <AvatarStack dark />
              <p className="text-sm text-[#f4f1ea]/70">
                Built for small teams<br className="sm:hidden" /> that move fast.
              </p>
            </div>
          </div>

          {/* Tilted dashboard + phone */}
          <div className="relative mx-auto w-full max-w-[34rem] lg:max-w-none">
            <Tilt>
              <div className="animate-float-slow relative rounded-3xl border border-[#f4f1ea]/15 bg-[#101c33]/90 p-3 shadow-[0_40px_90px_-24px_rgba(0,0,0,.8)] backdrop-blur">
                <div className="rounded-2xl bg-[#fffdf8] p-5 text-[#0b1220] sm:p-6">
                  <div className="flex items-center justify-between">
                    <h2 className="text-lg font-extrabold">Dashboard</h2>
                    <span className="flex items-center gap-1.5 rounded-full bg-[#fff0e2] px-2.5 py-1 text-[11px] font-bold text-[#dd5f00]">
                      <Sparkles aria-hidden className="h-3.5 w-3.5" /> AI Summary
                    </span>
                  </div>
                  <div className="mt-5 flex items-end justify-between">
                    <p className="text-sm font-semibold">Today&apos;s Tasks</p>
                    <p className="text-2xl font-extrabold text-[#f96d00]"><CountUp value={72} suffix="%" /></p>
                  </div>
                  <div className="mt-2 h-2 overflow-hidden rounded-full bg-[#ece5d8]">
                    <div className="animate-progress h-full rounded-full bg-gradient-to-r from-[#f96d00] to-[#ffb27a]" />
                  </div>
                  <p className="mt-2 text-xs text-[#5f6b7a]">8 of 11 tasks complete · sample workspace</p>

                  <div className="mt-5 rounded-2xl bg-[#f7f2e7] p-4">
                    <p className="text-sm font-bold">Team Chat</p>
                    <div className="mt-3 flex items-start gap-3">
                      <AvatarStack />
                      <div className="min-w-0 text-sm">
                        <p className="text-xs font-semibold text-[#047857]">● 5 teammates online</p>
                        <p className="mt-1"><span className="font-semibold">Sarah:</span> <span className="text-[#5f6b7a]">Uploaded the research doc for the Q4 plan</span></p>
                        <p className="mt-0.5 text-xs text-[#5f6b7a]">2m ago</p>
                      </div>
                    </div>
                  </div>

                  <div className="mt-4 grid grid-cols-3 gap-3 text-center">
                    {[
                      { label: "On-time", value: 96, suffix: "%", icon: CheckCheck },
                      { label: "Focus time", value: 4, suffix: "h+", icon: Timer },
                      { label: "Projects", value: 24, suffix: " active", icon: BarChart3 },
                    ].map((s) => (
                      <div key={s.label} className="rounded-xl border border-[#ddd3c0] bg-white p-3 transition-transform duration-300 hover:-translate-y-1">
                        <s.icon aria-hidden className="mx-auto h-4 w-4 text-[#f96d00]" />
                        <p className="mt-1 text-sm font-extrabold"><CountUp value={s.value} suffix={s.suffix} /></p>
                        <p className="text-[11px] text-[#5f6b7a]">{s.label}</p>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            </Tilt>

            {/* Phone mockup */}
            <div className="animate-pop absolute -bottom-10 -right-2 hidden w-44 rotate-6 sm:block lg:-right-6 lg:w-52" style={{ animationDelay: "700ms" }}>
              <div className="animate-float rounded-[1.8rem] border border-[#f4f1ea]/20 bg-[#0b1220] p-2 shadow-[0_32px_70px_-18px_rgba(0,0,0,.85)]">
                <div className="rounded-[1.45rem] bg-[#fffdf8] p-3.5 text-[#0b1220]">
                  <p className="text-center text-xs font-extrabold">Tasks &amp; Chat</p>
                  <p className="mt-3 text-[11px] font-bold uppercase tracking-wide text-[#5f6b7a]">Chats</p>
                  <p className="mt-1.5 flex items-center gap-2 text-xs font-semibold">
                    <span className="flex h-6 w-6 items-center justify-center rounded-full bg-[#2563eb] text-[9px] font-bold text-white">AC</span> Alex Chen
                  </p>
                  <p className="ml-8 mt-1.5 rounded-xl rounded-tl-sm bg-[#ffe3cc] p-2 text-[11px] leading-4">
                    Sounds good — I&apos;ll review the design by EOD
                  </p>
                  <p className="mt-3 text-[11px] font-bold uppercase tracking-wide text-[#5f6b7a]">Tasks</p>
                  <ul className="mt-1.5 space-y-2 text-[11px] font-medium">
                    {["Finalize pitch deck", "Review analytics report", "Send client proposal"].map((t) => (
                      <li key={t} className="flex items-center gap-1.5">
                        <span className="flex h-4 w-4 shrink-0 items-center justify-center rounded border border-[#f96d00] bg-[#fff0e2]">
                          <Check aria-hidden className="h-3 w-3 text-[#f96d00]" />
                        </span> {t}
                      </li>
                    ))}
                  </ul>
                  <div className="mt-3 flex justify-around border-t border-[#ece5d8] pt-2 text-[9px] font-semibold text-[#5f6b7a]">
                    <span>Tasks</span><span className="text-[#f96d00]">Chat</span><span>Stats</span><span>Profile</span>
                  </div>
                </div>
              </div>
            </div>

            {/* Floating badge */}
            <div className="animate-pop absolute -left-2 -top-8 sm:-left-8" style={{ animationDelay: "950ms" }}>
              <div className="animate-float-delay flex items-center gap-2.5 rounded-2xl border border-[#f4f1ea]/15 bg-[#101c33]/95 px-4 py-3 shadow-2xl backdrop-blur">
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#f96d00] text-white"><Bot aria-hidden className="h-5 w-5" /></span>
                <span className="text-xs leading-4"><span className="block font-bold">AI brief ready</span><span className="text-[#f4f1ea]/65">3 things need attention</span></span>
              </div>
            </div>
          </div>
        </div>

        {/* Marquee */}
        <div className="relative border-y border-[#f4f1ea]/10 bg-[#0e1930]/80 py-4">
          <div className="marquee-mask overflow-hidden">
            <div className="animate-marquee flex w-max items-center gap-10 pr-10">
              {[...marqueeItems, ...marqueeItems].map((item, i) => (
                <span key={i} className="flex items-center gap-10 whitespace-nowrap text-sm font-semibold uppercase tracking-wider text-[#f4f1ea]/60">
                  {item} <Sparkles aria-hidden className="h-4 w-4 text-[#f96d00]" />
                </span>
              ))}
            </div>
          </div>
        </div>
      </section>

      {/* ================= FEATURES ================= */}
      <section id="features" className="relative scroll-mt-8 bg-[#f4f1ea] py-20 text-[#0b1220] sm:py-24">
        <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <Reveal className="mx-auto max-w-2xl text-center">
            <p className="text-sm font-bold uppercase tracking-wider text-[#f96d00]">Why Brainiacs</p>
            <h2 className="mt-3 text-3xl font-extrabold tracking-tight sm:text-5xl">Less scattered work.<br />More shared momentum.</h2>
            <p className="mt-4 text-base leading-7 text-[#5f6b7a]">Give your team a calm place to coordinate, make progress, and stay connected to the bigger picture.</p>
          </Reveal>
          <div className="mt-12 grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {features.map((f, i) => (
              <Reveal key={f.title} delay={(i % 3) * 140} variant={i % 3 === 0 ? "left" : i % 3 === 2 ? "right" : "up"}>
                <article className="group h-full rounded-3xl border border-[#ddd3c0] bg-[#fffdf8] p-6 transition-all duration-500 hover:-translate-y-2 hover:border-[#f96d00]/50 hover:shadow-[0_28px_50px_-20px_rgba(11,18,32,.35)]">
                  <span className="flex h-12 w-12 items-center justify-center rounded-2xl bg-[#0b1220] text-[#f96d00] transition-all duration-500 group-hover:rotate-6 group-hover:scale-110 group-hover:bg-[#f96d00] group-hover:text-white">
                    <f.icon aria-hidden className="h-6 w-6" />
                  </span>
                  <h3 className="mt-5 text-lg font-bold">{f.title}</h3>
                  <p className="mt-2 text-sm leading-6 text-[#5f6b7a]">{f.description}</p>
                </article>
              </Reveal>
            ))}
          </div>

          {/* Stats band */}
          <Reveal variant="zoom" className="mt-14">
            <div className="relative overflow-hidden rounded-3xl bg-[#0b1220] px-6 py-10 text-[#f4f1ea] sm:px-10">
              <div aria-hidden className="animate-glow absolute -right-20 -top-24 h-64 w-64 rounded-full bg-[#f96d00]/30 blur-[80px]" />
              <div className="relative grid grid-cols-2 gap-8 text-center lg:grid-cols-4">
                {[
                  { value: 2, suffix: " min", label: "to set up your workspace" },
                  { value: 1, suffix: " tap", label: "for your AI daily brief" },
                  { value: 3, suffix: " boards", label: "free, forever" },
                  { value: 100, suffix: "%", label: "English, clear notifications" },
                ].map((s) => (
                  <div key={s.label}>
                    <p className="text-4xl font-extrabold text-[#f96d00] sm:text-5xl"><CountUp value={s.value} suffix={s.suffix} /></p>
                    <p className="mt-2 text-sm text-[#f4f1ea]/70">{s.label}</p>
                  </div>
                ))}
              </div>
            </div>
          </Reveal>
        </div>
      </section>

      {/* ================= PRODUCT PREVIEW ================= */}
      <Reveal variant="zoom">
        <LandingProductPreview />
      </Reveal>

      {/* ================= WORKFLOW ================= */}
      <section className="relative overflow-hidden py-20 sm:py-24">
        <div aria-hidden className="dot-grid absolute inset-0 opacity-40" />
        <div aria-hidden className="animate-glow-2 absolute -left-32 bottom-0 h-80 w-80 rounded-full bg-[#f96d00]/20 blur-[100px]" />
        <div className="relative mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <Reveal className="mx-auto max-w-2xl text-center">
            <p className="text-sm font-bold uppercase tracking-wider text-[#f96d00]">How it works</p>
            <h2 className="mt-3 text-3xl font-extrabold tracking-tight sm:text-5xl">A natural rhythm for team work</h2>
          </Reveal>
          <ol className="relative mt-14 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
            <div aria-hidden className="absolute left-0 right-0 top-10 hidden border-t-2 border-dashed border-[#f4f1ea]/15 lg:block" />
            {workflow.map((step, i) => (
              <Reveal key={step.title} delay={i * 160}>
                <li className="group relative h-full rounded-3xl border border-[#f4f1ea]/12 bg-[#101c33] p-6 transition-all duration-500 hover:-translate-y-2 hover:border-[#f96d00]/60 hover:shadow-[0_28px_50px_-20px_rgba(249,109,0,.45)]">
                  <div className="flex items-center justify-between">
                    <span className="flex h-12 w-12 items-center justify-center rounded-2xl bg-[#f96d00] text-white transition-transform duration-500 group-hover:-rotate-6 group-hover:scale-110">
                      <step.icon aria-hidden className="h-6 w-6" />
                    </span>
                    <span className="text-4xl font-extrabold text-[#f4f1ea]/15 transition-colors duration-500 group-hover:text-[#f96d00]/50">0{i + 1}</span>
                  </div>
                  <h3 className="mt-5 text-base font-bold">{step.title}</h3>
                  <p className="mt-2 text-sm leading-6 text-[#f4f1ea]/65">{step.description}</p>
                </li>
              </Reveal>
            ))}
          </ol>
        </div>
      </section>

      {/* ================= PRICING TEASER ================= */}
      <section className="bg-[#f4f1ea] py-20 text-[#0b1220] sm:py-24">
        <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <Reveal className="mx-auto max-w-2xl text-center">
            <p className="text-sm font-bold uppercase tracking-wider text-[#f96d00]">Pricing</p>
            <h2 className="mt-3 text-3xl font-extrabold tracking-tight sm:text-5xl">Start free. Grow when ready.</h2>
            <p className="mt-4 text-base leading-7 text-[#5f6b7a]">Simple, transparent pricing — no credit card to begin.</p>
          </Reveal>
          <div className="mt-12 grid items-stretch gap-5 md:grid-cols-3">
            {plans.map((plan, i) => (
              <Reveal key={plan.name} delay={i * 150} variant={i === 1 ? "zoom" : "up"} className="h-full">
                <article className={`flex h-full flex-col rounded-3xl p-7 transition-all duration-500 hover:-translate-y-2 ${plan.highlight ? "bg-[#0b1220] text-[#f4f1ea] shadow-[0_36px_70px_-24px_rgba(11,18,32,.7)] md:scale-[1.04]" : "border border-[#ddd3c0] bg-[#fffdf8] hover:shadow-[0_28px_50px_-22px_rgba(11,18,32,.35)]"}`}>
                  {plan.highlight && <p className="mb-4 w-fit rounded-full bg-[#f96d00] px-3 py-1 text-[11px] font-bold uppercase tracking-wide text-white">Most popular</p>}
                  <h3 className="text-xl font-extrabold">{plan.name}</h3>
                  <p className={`mt-1 text-sm ${plan.highlight ? "text-[#f4f1ea]/65" : "text-[#5f6b7a]"}`}>{plan.note}</p>
                  <p className="mt-6"><span className="text-5xl font-extrabold">{plan.price}</span> <span className={`text-sm ${plan.highlight ? "text-[#f4f1ea]/65" : "text-[#5f6b7a]"}`}>{plan.period}</span></p>
                  <ul className="mt-6 flex-1 space-y-2.5 text-sm">
                    {plan.points.map((p) => (
                      <li key={p} className="flex gap-2"><Check aria-hidden className="mt-0.5 h-4 w-4 shrink-0 text-[#f96d00]" />{p}</li>
                    ))}
                  </ul>
                  <Link href={entryHref} className={`mt-8 inline-flex min-h-12 items-center justify-center gap-2 rounded-xl px-5 text-sm font-bold transition-all duration-300 hover:-translate-y-0.5 ${plan.highlight ? "bg-[#f96d00] text-white hover:bg-[#ff7d1a]" : "bg-[#0b1220] text-[#f4f1ea] hover:bg-[#12233f]"}`}>
                    {entryLabel} <ArrowRight aria-hidden className="h-4 w-4" />
                  </Link>
                </article>
              </Reveal>
            ))}
          </div>
          <Reveal className="mt-8 text-center">
            <Link href="/pricing" className="text-sm font-bold text-[#dd5f00] underline-offset-4 hover:underline">Compare all plans →</Link>
          </Reveal>
        </div>
      </section>

      {/* ================= FINAL CTA ================= */}
      <section className="relative overflow-hidden py-20 sm:py-28">
        <div aria-hidden className="animate-gradient absolute inset-0 bg-gradient-to-br from-[#0b1220] via-[#16294d] to-[#3a1c05]" />
        <div aria-hidden className="dot-grid absolute inset-0 opacity-50" />
        <div aria-hidden className="animate-glow absolute left-1/2 top-0 h-72 w-72 -translate-x-1/2 rounded-full bg-[#f96d00]/30 blur-[100px]" />
        <Reveal variant="zoom" className="relative mx-auto max-w-3xl px-4 text-center sm:px-6">
          <span className="animate-float mx-auto flex h-16 w-16 items-center justify-center rounded-3xl bg-[#f96d00] text-white shadow-[0_20px_44px_-12px_rgba(249,109,0,.8)]">
            <LayoutDashboard aria-hidden className="h-8 w-8" />
          </span>
          <h2 className="mt-8 text-4xl font-extrabold tracking-tight sm:text-6xl">Bring your team&apos;s<br />work together.</h2>
          <p className="mx-auto mt-5 max-w-xl text-base leading-7 text-[#f4f1ea]/75 sm:text-lg">
            Boards, chat, and an AI brief for your day — set up in about 2 minutes, free to start.
          </p>
          <div className="mt-9 flex flex-col justify-center gap-3 sm:flex-row">
            <Link href={entryHref} className="group inline-flex items-center justify-center gap-2 rounded-xl bg-[#f96d00] px-8 py-4 text-sm font-bold text-white shadow-[0_16px_40px_-10px_rgba(249,109,0,.8)] transition-all duration-300 hover:-translate-y-1 hover:bg-[#ff7d1a]">
              {entryLabel} <ArrowRight aria-hidden className="h-4 w-4 transition-transform duration-300 group-hover:translate-x-1.5" />
            </Link>
            <Link href="/about" className="inline-flex items-center justify-center rounded-xl border border-[#f4f1ea]/30 px-8 py-4 text-sm font-semibold transition-all duration-300 hover:-translate-y-1 hover:bg-[#f4f1ea]/10">
              About Brainiacs
            </Link>
          </div>
        </Reveal>
      </section>
    </div>
  );
}
