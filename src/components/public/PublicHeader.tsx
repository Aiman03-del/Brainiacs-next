import { createClient } from "@/lib/supabase/server";
import BrandMark from "@/components/public/BrandMark";
import PublicNav from "@/components/public/PublicNav";

export default async function PublicHeader() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  return (
    <header className="sticky top-0 z-40 border-b border-[#f4f1ea]/10 bg-[#0b1220]/92 text-[#f4f1ea] backdrop-blur-md">
      <div className="mx-auto flex min-h-[4.5rem] max-w-7xl items-center justify-between gap-4 px-4 sm:px-6 lg:px-8">
        <BrandMark light />
        <PublicNav isAuthenticated={Boolean(user)} />
      </div>
    </header>
  );
}
