import { DropLoader } from "@/components/pwa/drop-loader";

export default function SubmitLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Preparing story drop composer..."
        sublabel="Ready for your link, insight, or GitHub repo"
      />
    </div>
  );
}
