import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import { UIProviders } from "@/components/ui/UIProviders";
import { THEME_INIT_SCRIPT } from "@/lib/theme";
import "./globals.css";

const APP_VERSION = "1.0.1";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

const SITE_URL = "https://brainiacs-next.vercel.app";

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "Brainiacs - Team Collaboration",
    template: "%s | Brainiacs",
  },
  description:
    "Plan work on Kanban boards, chat with your team, run polls and stay on top of tasks in one place.",
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, "max-image-preview": "large" } },
  openGraph: {
    title: "Brainiacs - Team Collaboration",
    description:
      "Plan work on Kanban boards, chat with your team, run polls and stay on top of tasks in one place.",
    url: SITE_URL,
    siteName: "Brainiacs",
    type: "website",
    locale: "en_US",
    images: [{ url: "/og-image.png", width: 1200, height: 630, alt: "Brainiacs" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Brainiacs - Team Collaboration",
    description:
      "Plan work on Kanban boards, chat with your team, run polls and stay on top of tasks in one place.",
    images: ["/og-image.png"],
  },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html
      lang="en"
      data-app-version={APP_VERSION}
      suppressHydrationWarning
      className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}
    >
      <head>
        <script dangerouslySetInnerHTML={{ __html: THEME_INIT_SCRIPT }} />
        <script
          async
          src="https://www.googletagmanager.com/gtag/js?id=G-XMS4HXG30H"
        />
        <script
          dangerouslySetInnerHTML={{
            __html: `window.dataLayer = window.dataLayer || [];function gtag(){dataLayer.push(arguments);}gtag('js', new Date());gtag('config', 'G-XMS4HXG30H');`,
          }}
        />
      </head>
      <body className="min-h-full flex flex-col">
        <UIProviders>{children}</UIProviders>
      </body>
    </html>
  );
}


