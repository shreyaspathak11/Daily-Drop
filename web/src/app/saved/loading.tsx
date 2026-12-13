import { DropLoader } from "@/components/pwa/drop-loader";

export default function SavedLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Opening your reading vault..."
        sublabel="Loading your saved AI & tech stories"
      />
    </div>
  );
}
