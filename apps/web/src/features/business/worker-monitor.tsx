import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
async function readMonitor() {
  const db = database();
  const [status, pending, total, failures] = await Promise.all([
    db.workerStatus.findUnique({ where: { id: "slotswap-background" } }),
    db.outboxEvent.count({
      where: {
        failedAt: null,
        deliveredAt: null,
        dispatchAfter: { lte: new Date() },
      },
    }),
    db.outboxEvent.count({ where: { failedAt: { not: null } } }),
    db.outboxEvent.findMany({
      where: { failedAt: { not: null } },
      orderBy: { failedAt: "desc" },
      take: 20,
      select: { kind: true, id: true, attempts: true, failedAt: true },
    }),
  ]);
  const overdue = status && Date.now() - status.seenAt.getTime() > 60000;
  return { status, pending, total, failures, overdue };
}
export async function WorkerMonitor() {
  const { status, pending, total, failures, overdue } = await readMonitor();
  return (
    <Card className="my-5 gap-3 p-6">
      <h2>Background worker</h2>
      <p>
        {!status
          ? "Awaiting first heartbeat"
          : overdue
            ? "Heartbeat overdue"
            : "Worker online"}
      </p>
      {status && (
        <p>
          Last heartbeat {status.seenAt.toISOString()} · {status.waiting}{" "}
          waiting · {status.active} active · {status.delayed} delayed ·{" "}
          {status.failed} failed jobs
        </p>
      )}
      <p>
        {pending} events ready to dispatch · {total} failed events
      </p>
      {failures.length > 0 && (
        <ul>
          {failures.map((f) => (
            <li key={f.id}>
              {f.kind} · {f.attempts} attempts · {f.failedAt?.toISOString()} ·{" "}
              {f.id}
            </li>
          ))}
        </ul>
      )}
    </Card>
  );
}
