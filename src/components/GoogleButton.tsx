"use client";

import { useState } from "react";
import { LoaderCircle } from "lucide-react";
import { createClient } from "@/lib/supabase/client";

interface GoogleButtonProps {
  label?: string;
}

export default function GoogleButton({
  label = "Continue with Google",
}: GoogleButtonProps) {
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  const handleGoogle = async () => {
    setError("");
    setLoading(true);
    try {
      const supabase = createClient();
      const { error: oauthError } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo: `${window.location.origin}/auth/callback`,
        },
      });
      if (oauthError) {
        setError(
          "Google sign-in is not available right now. Please sign in with your email and password, or try again later.",
        );
        setLoading(false);
      }
    } catch {
      setError(
        "Google sign-in could not start. Please check your connection and try again, or sign in with your email and password.",
      );
      setLoading(false);
    }
  };

  return (
    <div>
      <button
        type="button"
        onClick={handleGoogle}
        disabled={loading}
        aria-busy={loading}
        className="inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-lg border border-border bg-surface px-4 py-2 font-medium text-foreground transition-colors hover:bg-surface-hover disabled:cursor-wait disabled:opacity-65"
      >
        {loading && <LoaderCircle aria-hidden="true" className="h-4 w-4 animate-spin" />}
        {loading ? "Redirecting to Google..." : label}
      </button>
      {error && (
        <p role="alert" className="mt-3 rounded-md bg-danger-soft px-3 py-2.5 text-sm text-danger">
          {error}
        </p>
      )}
    </div>
  );
}
