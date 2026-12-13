import { DropLoader } from "@/components/pwa/drop-loader";

export default function FeedbackLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Opening feedback form..."
        sublabel="Share ideas, bug reports, or feature requests"
      />
    </div>
  );
}
