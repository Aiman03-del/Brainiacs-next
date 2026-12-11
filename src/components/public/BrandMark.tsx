import Image from "next/image";
import Link from "next/link";

export default function BrandMark({ light = false }: { light?: boolean }) {
  return (
    <Link
      href="/"
      aria-label="Brainiacs home"
      className="inline-flex items-center rounded-md focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
    >
      <Image
        src={light ? "/brand/logo-light.png" : "/brand/logo-mark.png"}
        alt=""
        width={1009}
        height={486}
        priority
        unoptimized
        className="h-8 w-auto"
      />
    </Link>
  );
}
