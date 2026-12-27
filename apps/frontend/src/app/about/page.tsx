import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "About",
};

export default function AboutPage() {
  return (
    <main className="page-content">
      <p className="eyebrow">Example route</p>
      <h1>About this starter</h1>
      <p>
        This page lives at <code>src/app/about/page.tsx</code>, so Next.js
        exposes it at <code>/about</code>.
      </p>
    </main>
  );
}
