import { DropLoader } from "@/components/pwa/drop-loader";

export default function DropDetailLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Opening story & squad chat..."
        sublabel="Fetching summary, reactions, and builder comments"
      />
    </div>
  );
}
