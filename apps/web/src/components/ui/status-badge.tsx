export function StatusBadge({ status }: { status: string }) {
  return (
    <span className="record-status" data-status={status}>
      {status.toLowerCase().replaceAll("_", " ")}
    </span>
  );
}
