"use client";

import { useSyncExternalStore } from "react";
import Link from "next/link";
import { Check, Rocket, X } from "lucide-react";

const DISMISS_KEY = "brainiacs-onboarding-dismissed";

function subscribe(callback: () => void) {
  window.addEventListener("storage", callback);
  return () => window.removeEventListener("storage", callback);
}

function readDismissed(): boolean {
  try {
    return window.localStorage.getItem(DISMISS_KEY) === "1";
  } catch {
    return false;
  }
}

interface OnboardingChecklistProps {
  hasBoard: boolean;
  hasTask: boolean;
  hasTeammate: boolean;
  hasMessage: boolean;
}

export default function OnboardingChecklist({
  hasBoard,
  hasTask,
  hasTeammate,
  hasMessage,
}: OnboardingChecklistProps) {
  const dismissed = useSyncExternalStore(subscribe, readDismissed, () => true);

  const steps = [
    {
      label: "Create your first board",
      hint: "One board per project keeps work easy to find.",
      href: "/dashboard/boards",
      done: hasBoard,
    },
    {
      label: "Add your first task",
      hint: "Give it an owner and a due date.",
      href: "/dashboard/tasks",
      done: hasTask,
    },
    {
      label: "Invite a teammate",
      hint: "Small teams move faster together.",
      href: "/dashboard/boards",
      done: hasTeammate,
    },
    {
      label: "Send your first message",
      hint: "Keep the conversation next to the work.",
      href: "/dashboard/messenger",
      done: hasMessage,
    },
  ];
  const doneCount = steps.filter((step) => step.done).length;

  if (dismissed || doneCount === steps.length) return null;

  function dismiss() {
    try {
      window.localStorage.setItem(DISMISS_KEY, "1");
      window.dispatchEvent(new StorageEvent("storage"));
    } catch {
      // Storage unavailable; the checklist simply stays for this session.
    }
  }

  return (
    <section
      className="rounded-xl border border-border bg-surface p-4 sm:p-5"
      aria-labelledby="onboarding-title"
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-3">
          <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
            <Rocket aria-hidden="true" className="h-5 w-5" />
          </span>
          <div>
            <h2 id="onboarding-title" className="font-semibold text-foreground">
              Set up in about 2 minutes
            </h2>
            <p className="mt-0.5 text-sm text-muted">
              {doneCount} of {steps.length} done — finish these and your team
              is ready to work.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={dismiss}
          aria-label="Dismiss setup checklist"
          className="inline-flex h-11 w-11 shrink-0 items-center justify-center rounded-md text-muted transition-colors hover:bg-surface-hover hover:text-foreground focus-visible:outline-2 focus-visible:outline-primary"
        >
          <X aria-hidden="true" className="h-4 w-4" />
        </button>
      </div>

      <div
        className="mt-4 h-2 overflow-hidden rounded-full bg-surface-muted"
        role="progressbar"
        aria-valuenow={doneCount}
        aria-valuemin={0}
        aria-valuemax={steps.length}
        aria-label="Setup progress"
      >
        <div
          className="h-full rounded-full bg-primary transition-[width] duration-300"
          style={{ width: `${(doneCount / steps.length) * 100}%` }}
        />
      </div>

      <ol className="mt-4 grid gap-2 sm:grid-cols-2">
        {steps.map((step) => (
          <li key={step.label}>
            <Link
              href={step.href}
              className="flex min-h-11 items-center gap-3 rounded-lg border border-border px-3 py-2.5 transition-colors hover:bg-surface-hover focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
            >
              <span
                aria-hidden="true"
                className={`flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs font-semibold ${
                  step.done
                    ? "bg-primary text-primary-foreground"
                    : "bg-surface-muted text-muted"
                }`}
              >
                {step.done ? <Check className="h-3.5 w-3.5" /> : ""}
              </span>
              <span className="min-w-0">
                <span
                  className={`block truncate text-sm font-medium ${
                    step.done ? "text-muted line-through" : "text-foreground"
                  }`}
                >
                  {step.label}
                </span>
                <span className="block truncate text-xs text-muted">{step.hint}</span>
              </span>
            </Link>
          </li>
        ))}
      </ol>
    </section>
  );
}
