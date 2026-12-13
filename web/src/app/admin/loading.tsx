import { DropLoader } from "@/components/pwa/drop-loader";

export default function AdminLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center bg-[#0B1120] px-6">
      <DropLoader
        label="Opening Admin Newsroom..."
        sublabel="Organizing Unposted, Draft, and Posted stories by day"
      />
    </div>
  );
}
