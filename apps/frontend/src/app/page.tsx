import Link from "next/link";

export default function HomePage() {
  return (
    <main className="page-content">
      <p className="eyebrow">Next.js App Router starter</p>
      <h1>Start building.</h1>
      <p>
        Your application is ready. Add routes inside <code>src/app</code> and
        move feature-specific UI into <code>src/features</code> when it grows.
      </p>
      <Link className="text-link" href="/about">
        Explore the starter
      </Link>
    </main>
  );
}
