import { DropLoader } from "@/components/pwa/drop-loader";

export default function ActivityLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Tuning into live community pulse..."
        sublabel="Loading recent reactions, comments, and member tips"
      />
    </div>
  );
}
