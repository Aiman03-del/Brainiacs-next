"use client";

import { useState } from "react";
import { Bot, LoaderCircle, Sparkles } from "lucide-react";

interface AiSummaryCardProps {
  /** Plain-English snapshot of the workspace, built on the server. */
  snapshot: string;
}

export default function AiSummaryCard({ snapshot }: AiSummaryCardProps) {
  const [summary, setSummary] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function generateSummary() {
    setLoading(true);
    setError("");
    setSummary("");
    try {
      const response = await fetch("/api/chat", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          messages: [
            {
              role: "user",
              content:
                "Summarize my team workspace in English in at most 4 short lines. " +
                "Say what needs attention first, then the next best step. " +
                "Use only this data, do not invent anything:\n" +
                snapshot,
            },
          ],
        }),
      });
      if (!response.ok || !response.body) {
        const data = (await response.json().catch(() => null)) as {
          error?: string;
        } | null;
        throw new Error(data?.error || "The AI summary is unavailable right now.");
      }
      const reader = response.body.getReader();
      const decoder = new TextDecoder();
      let text = "";
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        text += decoder.decode(value, { stream: true });
        setSummary(text);
      }
      if (!text.trim()) throw new Error("The AI summary came back empty. Try again.");
    } catch (caught) {
      setError(
        caught instanceof Error
          ? caught.message
          : "The AI summary is unavailable right now.",
      );
    } finally {
      setLoading(false);
    }
  }

  return (
    <section
      className="rounded-xl border border-[#12233f] bg-[#0b1220] p-4 text-[#f4f1ea] sm:p-5"
      aria-labelledby="ai-summary-title"
    >
      <span className="flex h-9 w-9 items-center justify-center rounded-lg bg-[#f96d00] text-white">
        <Bot aria-hidden="true" className="h-5 w-5" />
      </span>
      <h2 id="ai-summary-title" className="mt-3 font-semibold">
        AI workspace summary
      </h2>
      <p className="mt-1 text-sm leading-6 text-[#f4f1ea]/70">
        One tap turns your boards, tasks, and latest messages into a short
        English brief — what needs attention first, and the next best step.
      </p>

      {summary && (
        <p className="mt-3 whitespace-pre-line rounded-lg bg-white/10 p-3 text-sm leading-6">
          {summary}
        </p>
      )}
      {error && (
        <p role="alert" className="mt-3 rounded-lg bg-white/10 p-3 text-sm leading-6">
          {error}
        </p>
      )}

      <button
        type="button"
        onClick={generateSummary}
        disabled={loading}
        className="mt-4 inline-flex min-h-11 items-center gap-2 rounded-lg bg-[#f96d00] px-4 text-sm font-semibold text-white transition-colors hover:bg-[#dd5f00] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#f96d00] disabled:cursor-not-allowed disabled:opacity-60"
      >
        {loading ? (
          <LoaderCircle aria-hidden="true" className="h-4 w-4 animate-spin" />
        ) : (
          <Sparkles aria-hidden="true" className="h-4 w-4" />
        )}
        {loading ? "Summarizing..." : summary ? "Refresh summary" : "Summarize my workspace"}
      </button>
    </section>
  );
}
