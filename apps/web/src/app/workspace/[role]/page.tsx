import Link from "next/link";
import { notFound } from "next/navigation";
import { CalendarDays, ArrowLeft } from "lucide-react";
import { Card } from "@/components/ui/card";
import { workspaces, type Workspace } from "@/lib/workspaces";
type Props = { params: Promise<{ role: string }> };
function getWorkspace(role: string) {
  if (!Object.hasOwn(workspaces, role)) notFound();
  return workspaces[role as Workspace];
}
export function generateStaticParams() {
  return Object.keys(workspaces).map((role) => ({ role }));
}
export async function generateMetadata({ params }: Props) {
  return { title: getWorkspace((await params).role).title };
}
export default async function WorkspacePage({ params }: Props) {
  const { role } = await params;
  const current = getWorkspace(role);
  return (
    <main id="main" tabIndex={-1} className="wrap workspace">
      <Link href="/" className="back">
        <ArrowLeft size={16} /> Explore
      </Link>
      <p className="context">Workspace preview</p>
      <h1>{current.title}</h1>
      <nav aria-label="Workspace previews">
        {Object.entries(workspaces).map(([key, data]) => (
          <Link
            aria-current={role === key ? "page" : undefined}
            key={key}
            href={"/workspace/" + key}
          >
            {data.label}
          </Link>
        ))}
      </nav>
      <Card className="workspace-empty">
        <CalendarDays size={36} />
        <h2>{current.empty}</h2>
        <p>{current.detail}</p>
      </Card>
    </main>
  );
}
