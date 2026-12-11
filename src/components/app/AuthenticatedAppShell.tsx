"use client";

import { useEffect, useRef, useState } from "react";
import type { KeyboardEvent, ReactNode } from "react";
import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  Bot,
  LayoutDashboard,
  ListChecks,
  MessageSquare,
  PanelsTopLeft,
  Menu,
  PanelLeftClose,
  PanelLeftOpen,
  X,
} from "lucide-react";
import AccountMenu from "@/components/app/AccountMenu";
import AppNavigation from "@/components/app/AppNavigation";
import Avatar from "@/components/Avatar";
import InvitesBell from "@/components/InvitesBell";
import TaskReminders from "@/components/app/TaskReminders";
import GlobalSearch from "@/components/search/GlobalSearch";
import type { BoardInvite } from "@/types";
import type { UserSettings } from "@/lib/settings";
import { findNavigationItem } from "@/lib/navigation";

interface AuthenticatedAppShellProps {
  children: ReactNode;
  userId: string;
  name: string;
  email: string;
  photoUrl: string | null;
  initialInvites: BoardInvite[];
  settings: UserSettings;
}

export default function AuthenticatedAppShell({
  children,
  userId,
  name,
  email,
  photoUrl,
  initialInvites,
  settings,
}: AuthenticatedAppShellProps) {
  const pathname = usePathname();
  const [collapsed, setCollapsed] = useState(false);
  const [mobileOpen, setMobileOpen] = useState(false);
  const menuButtonRef = useRef<HTMLButtonElement>(null);
  const closeButtonRef = useRef<HTMLButtonElement>(null);
  const mobileNavigationWasOpenRef = useRef(false);
  const activeItem = findNavigationItem(pathname);

  useEffect(() => {
    if (mobileOpen) {
      mobileNavigationWasOpenRef.current = true;
      closeButtonRef.current?.focus();
    } else if (mobileNavigationWasOpenRef.current) {
      mobileNavigationWasOpenRef.current = false;
      menuButtonRef.current?.focus();
    }
  }, [mobileOpen]);

  useEffect(() => {
    if (!mobileOpen) return;
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    const handleKeyDown = (event: globalThis.KeyboardEvent) => {
      if (event.key === "Escape") {
        setMobileOpen(false);
      }
    };
    document.addEventListener("keydown", handleKeyDown);
    return () => {
      document.removeEventListener("keydown", handleKeyDown);
      document.body.style.overflow = previousOverflow;
    };
  }, [mobileOpen]);

  const closeMobileNavigation = () => {
    setMobileOpen(false);
  };

  const handleDrawerKeyDown = (event: KeyboardEvent<HTMLElement>) => {
    if (event.key !== "Tab") return;
    const controls = event.currentTarget.querySelectorAll<HTMLElement>(
      'a[href], button:not([disabled])',
    );
    const first = controls[0];
    const last = controls[controls.length - 1];
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault();
      last?.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first?.focus();
    }
  };

  return (
    <div className="min-h-screen bg-background lg:flex">
      <TaskReminders userId={userId} enabled={settings.notify_task_reminders} />
      <aside
        className={`sticky top-0 hidden h-screen shrink-0 flex-col border-r border-[#12233f] bg-[#0b1220] px-3 py-4 text-[#f4f1ea] transition-[width] duration-200 lg:flex ${collapsed ? "w-19" : "w-64"}`}
      >
        <div className={`mb-7 flex min-h-10 items-center ${collapsed ? "justify-center" : "justify-between px-2"}`}>
          <Link
            href="/dashboard"
            aria-label="Brainiacs dashboard"
            className="flex min-w-0 items-center gap-2 rounded-md text-[#f4f1ea] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
          >
            <span className="flex h-9 shrink-0 items-center justify-center rounded-lg bg-[#f4f1ea] px-1.5"><Image src="/brand/logo-mark.png" alt="" unoptimized width={1009} height={486} className="h-6 w-auto" /></span>
            {!collapsed && <span className="truncate text-lg font-bold">Brainiacs</span>}
          </Link>
          {!collapsed && (
            <button
              type="button"
              onClick={() => setCollapsed(true)}
              aria-label="Collapse sidebar"
              title="Collapse sidebar"
              className="rounded-md p-2 text-[#f4f1ea]/60 hover:bg-white/10 hover:text-white focus-visible:outline-2 focus-visible:outline-primary"
            >
              <PanelLeftClose aria-hidden="true" className="h-4 w-4" />
            </button>
          )}
        </div>

        {collapsed && (
          <button
            type="button"
            onClick={() => setCollapsed(false)}
            aria-label="Expand sidebar"
            title="Expand sidebar"
            className="mb-4 self-center rounded-md p-2 text-[#f4f1ea]/60 hover:bg-white/10 hover:text-white focus-visible:outline-2 focus-visible:outline-primary"
          >
            <PanelLeftOpen aria-hidden="true" className="h-4 w-4" />
          </button>
        )}

        <AppNavigation collapsed={collapsed} dark />

        <div className={`mt-auto border-t border-white/10 pt-3 ${collapsed ? "flex justify-center" : ""}`}>
          <AccountMenu name={name} email={email} photoUrl={photoUrl} collapsed={collapsed} dark />
        </div>
      </aside>

      <div className="min-w-0 flex-1" inert={mobileOpen}>
        <header className="sticky top-0 z-30 flex min-h-16 items-center justify-between gap-3 border-b border-border bg-surface px-3 sm:px-5">
          <div className="flex min-w-0 items-center gap-3">
            <button
              ref={menuButtonRef}
              type="button"
              onClick={() => setMobileOpen(true)}
              aria-label="Open navigation menu"
              aria-expanded={mobileOpen}
              aria-controls="mobile-app-navigation"
              className="inline-flex h-11 w-11 items-center justify-center rounded-md text-muted hover:bg-surface-hover hover:text-foreground focus-visible:outline-2 focus-visible:outline-primary lg:hidden"
            >
              <Menu aria-hidden="true" className="h-5 w-5" />
            </button>
            <Link href="/dashboard" aria-label="Brainiacs dashboard" className="flex min-w-0 items-center gap-2 lg:hidden">
              <span className="flex h-9 shrink-0 items-center justify-center rounded-lg bg-[#f4f1ea] px-1.5"><Image src="/brand/logo-mark.png" alt="" unoptimized width={1009} height={486} className="h-6 w-auto" /></span>
              <span className="max-w-36 truncate font-semibold text-foreground">
                {activeItem?.label ?? "Workspace"}
              </span>
            </Link>
            <p className="hidden truncate text-sm font-semibold text-foreground lg:block">
              {activeItem?.label ?? "Workspace"}
            </p>
          </div>

          <div className="ml-auto flex shrink-0 items-center gap-1.5 sm:gap-3">
            <GlobalSearch />
            <InvitesBell
              userId={userId}
              initialInvites={initialInvites}
              notifyOnInvite={settings.notify_invites}
            />
            <Link
              href="/dashboard/profile"
              aria-label={`Open profile for ${name}`}
              title="Profile"
              className="inline-flex min-h-11 min-w-11 items-center justify-center rounded-full focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
            >
              <Avatar name={name} src={photoUrl} size={32} />
            </Link>
          </div>
        </header>

        <main className="min-w-0 p-4 pb-24 sm:p-6 sm:pb-24 lg:pb-6">{children}</main>
      </div>

      <nav
        aria-label="Quick navigation"
        className="fixed inset-x-0 bottom-0 z-40 grid grid-cols-5 border-t border-[#12233f] bg-[#0b1220] px-1 pb-[env(safe-area-inset-bottom)] text-[#f4f1ea] lg:hidden"
      >
        {[
          { href: "/dashboard", label: "Home", icon: LayoutDashboard },
          { href: "/dashboard/boards", label: "Boards", icon: PanelsTopLeft },
          { href: "/dashboard/messenger", label: "Messages", icon: MessageSquare },
          { href: "/dashboard/tasks", label: "Tasks", icon: ListChecks },
          { href: "/dashboard/ai", label: "AI", icon: Bot },
        ].map((item) => {
          const active =
            pathname === item.href ||
            (item.href !== "/dashboard" && pathname.startsWith(`${item.href}/`));
          const Icon = item.icon;
          return (
            <Link
              key={item.href}
              href={item.href}
              aria-current={active ? "page" : undefined}
              className={`flex min-h-14 flex-col items-center justify-center gap-0.5 rounded-lg text-[11px] font-medium focus-visible:outline-2 focus-visible:outline-primary ${
                active ? "text-[#f96d00]" : "text-[#f4f1ea]/70"
              }`}
            >
              <Icon aria-hidden="true" className="h-5 w-5" />
              {item.label}
            </Link>
          );
        })}
      </nav>

      {mobileOpen && (
        <div className="fixed inset-0 z-50 lg:hidden">
          <button
            type="button"
            aria-label="Close navigation menu"
            onClick={closeMobileNavigation}
            className="absolute inset-0 h-full w-full bg-overlay"
          />
          <aside
            id="mobile-app-navigation"
            role="dialog"
            aria-modal="true"
            aria-label="Application navigation"
            onKeyDown={handleDrawerKeyDown}
            className="relative flex h-full w-80 max-w-[calc(100vw-3rem)] flex-col border-r border-[#12233f] bg-[#0b1220] px-4 py-4 text-[#f4f1ea] shadow-xl"
          >
            <div className="mb-6 flex min-h-10 items-center justify-between">
              <Link href="/dashboard" onClick={closeMobileNavigation} className="flex items-center gap-2 font-semibold text-[#f4f1ea]">
                <span className="flex h-9 shrink-0 items-center justify-center rounded-lg bg-[#f4f1ea] px-1.5"><Image src="/brand/logo-mark.png" alt="" unoptimized width={1009} height={486} className="h-6 w-auto" /></span>Brainiacs
              </Link>
              <button
                ref={closeButtonRef}
                type="button"
                onClick={closeMobileNavigation}
                aria-label="Close navigation menu"
                className="inline-flex h-11 w-11 items-center justify-center rounded-md text-[#f4f1ea]/70 hover:bg-white/10 hover:text-white focus-visible:outline-2 focus-visible:outline-primary"
              >
                <X aria-hidden="true" className="h-5 w-5" />
              </button>
            </div>
            <AppNavigation mobile dark onNavigate={closeMobileNavigation} />
            <div className="mt-auto border-t border-white/10 pt-3">
              <AccountMenu name={name} email={email} photoUrl={photoUrl} dark />
            </div>
          </aside>
        </div>
      )}
    </div>
  );
}