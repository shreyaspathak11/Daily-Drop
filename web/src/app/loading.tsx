import { DropLoader } from "@/components/pwa/drop-loader";

export default function AppLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader label="Dropping today's latest stories..." />
    </div>
  );
}
