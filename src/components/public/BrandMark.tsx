import Image from "next/image";
import Link from "next/link";

export default function BrandMark({ light = false }: { light?: boolean }) {
  return (
    <Link
      href="/"
      aria-label="Brainiacs home"
      className="inline-flex items-center gap-2.5 rounded-md focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
    >
      <span className="flex h-9 items-center justify-center rounded-lg bg-[#f4f1ea] px-1.5">
        <Image
          src="/brand/logo-mark.png"
          alt=""
          width={1009}
          height={486}
          priority
          unoptimized
          className="h-6 w-auto"
        />
      </span>
      <span className={`text-lg font-bold ${light ? "text-[#f4f1ea]" : "text-foreground"}`}>Brainiacs</span>
    </Link>
  );
}
