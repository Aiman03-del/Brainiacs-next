import type { MetadataRoute } from "next";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        allow: "/",
        // Private app and auth routes stay out of search indexes.
        disallow: [
          "/dashboard",
          "/dashboard/",
          "/login",
          "/signup",
          "/forgot-password",
          "/reset-password",
          "/auth/",
          "/api/",
          "/design",
        ],
      },
    ],
    sitemap: "https://brainiacs-next.vercel.app/sitemap.xml",
  };
}
