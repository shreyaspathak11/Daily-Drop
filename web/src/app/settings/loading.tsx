import { DropLoader } from "@/components/pwa/drop-loader";

export default function SettingsLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Loading your preferences..."
        sublabel="Theme, reading size, audio speed, and account"
      />
    </div>
  );
}
