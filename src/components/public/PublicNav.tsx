"use client";

import Link from "next/link";
import { useState } from "react";
import { ArrowRight, LogIn, Menu, X } from "lucide-react";

export default function PublicNav({
  isAuthenticated,
}: {
  isAuthenticated: boolean;
}) {
  const [menuOpen, setMenuOpen] = useState(false);
  const entryHref = isAuthenticated ? "/dashboard" : "/signup";
  const entryLabel = isAuthenticated ? "Open Dashboard" : "Get Started";

  return (
    <nav aria-label="Public navigation" className="relative">
      <div className="hidden items-center gap-7 md:flex">
        <Link
          href="/#features"
          className="text-sm font-medium text-[#f4f1ea]/75 transition-colors hover:text-[#f96d00] focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
        >
          Features
        </Link>
        <Link href="/pricing" className="text-sm font-medium text-[#f4f1ea]/75 transition-colors hover:text-[#f96d00]">Pricing</Link>
        <Link href="/about" className="text-sm font-medium text-[#f4f1ea]/75 transition-colors hover:text-[#f96d00]">About</Link>
        <Link href="/faq" className="text-sm font-medium text-[#f4f1ea]/75 transition-colors hover:text-[#f96d00]">FAQ</Link>
        {!isAuthenticated && (
          <Link
            href="/login"
            className="inline-flex items-center gap-2 text-sm font-medium text-[#f4f1ea] transition-colors hover:text-[#f96d00] focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
          >
            <LogIn aria-hidden="true" className="h-4 w-4" />
            Sign In
          </Link>
        )}
        <Link
          href={entryHref}
          className="inline-flex min-h-10 items-center gap-2 rounded-lg bg-primary px-4 text-sm font-semibold text-primary-foreground transition-colors hover:bg-primary-hover focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
        >
          {entryLabel}
          <ArrowRight aria-hidden="true" className="h-4 w-4" />
        </Link>
      </div>

      <div className="md:hidden">
        <button
          type="button"
          aria-label={menuOpen ? "Close navigation menu" : "Open navigation menu"}
          aria-expanded={menuOpen}
          aria-controls="public-mobile-menu"
          onClick={() => setMenuOpen((open) => !open)}
          className="flex h-11 w-11 items-center justify-center rounded-lg border border-[#f4f1ea]/25 text-[#f4f1ea] transition-colors hover:bg-[#f4f1ea]/10 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
        >
          {menuOpen ? (
            <X aria-hidden="true" className="h-5 w-5" />
          ) : (
            <Menu aria-hidden="true" className="h-5 w-5" />
          )}
        </button>
        {menuOpen && (
          <div
            id="public-mobile-menu"
            className="absolute right-0 top-full z-30 mt-3 w-64 rounded-xl border border-[#f4f1ea]/15 bg-[#101c33] p-3 shadow-2xl"
          >
            <Link
              href="/#features"
              onClick={() => setMenuOpen(false)}
              className="block rounded-lg px-3 py-3 text-sm font-medium text-[#f4f1ea] hover:bg-[#f4f1ea]/10 focus-visible:outline focus-visible:outline-2 focus-visible:outline-primary"
            >
              Features
            </Link>
            <Link href="/pricing" onClick={() => setMenuOpen(false)} className="block rounded-lg px-3 py-3 text-sm font-medium text-[#f4f1ea] hover:bg-[#f4f1ea]/10">Pricing</Link>
            <Link href="/about" onClick={() => setMenuOpen(false)} className="block rounded-lg px-3 py-3 text-sm font-medium text-[#f4f1ea] hover:bg-[#f4f1ea]/10">About</Link>
            <Link href="/faq" onClick={() => setMenuOpen(false)} className="block rounded-lg px-3 py-3 text-sm font-medium text-[#f4f1ea] hover:bg-[#f4f1ea]/10">FAQ</Link>
            {!isAuthenticated && (
              <Link
                href="/login"
                onClick={() => setMenuOpen(false)}
                className="flex items-center gap-2 rounded-lg px-3 py-3 text-sm font-medium text-[#f4f1ea] hover:bg-[#f4f1ea]/10 focus-visible:outline focus-visible:outline-2 focus-visible:outline-primary"
              >
                <LogIn aria-hidden="true" className="h-4 w-4" />
                Sign In
              </Link>
            )}
            <Link
              href={entryHref}
              onClick={() => setMenuOpen(false)}
              className="mt-2 flex min-h-11 items-center justify-center gap-2 rounded-lg bg-primary px-3 text-sm font-semibold text-primary-foreground hover:bg-primary-hover focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
            >
              {entryLabel}
              <ArrowRight aria-hidden="true" className="h-4 w-4" />
            </Link>
          </div>
        )}
      </div>
    </nav>
  );
}