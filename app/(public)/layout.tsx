import PublicHeader from "@/components/public/PublicHeader";
import PublicFooter from "@/components/public/PublicFooter";
import type { ReactNode } from "react";

const jsonLd = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      "@id": "https://brainiacs-next.vercel.app/#organization",
      name: "Brainiacs",
      url: "https://brainiacs-next.vercel.app",
      logo: "https://brainiacs-next.vercel.app/brand/logo-mark.png",
    },
    {
      "@type": "WebSite",
      "@id": "https://brainiacs-next.vercel.app/#website",
      name: "Brainiacs",
      url: "https://brainiacs-next.vercel.app",
      inLanguage: "en",
      publisher: { "@id": "https://brainiacs-next.vercel.app/#organization" },
    },
    {
      "@type": "SoftwareApplication",
      name: "Brainiacs",
      url: "https://brainiacs-next.vercel.app",
      applicationCategory: "BusinessApplication",
      operatingSystem: "Web",
      description:
        "Team collaboration workspace with Kanban boards, team chat, polls, a leaderboard, an activity log and an AI assistant.",
      offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
    },
  ],
};

export default function PublicLayout({ children }: { children: ReactNode }) {
  return (
    <div className="flex min-h-screen flex-col bg-background">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
      <PublicHeader />
      <main className="flex-1">{children}</main>
      <PublicFooter />
    </div>
  );
}
