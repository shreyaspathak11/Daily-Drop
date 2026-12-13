import { DropLoader } from "@/components/pwa/drop-loader";

export default function AppLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Brewing today's AI & tech shorts..."
        sublabel="Fetching the freshest stories for your feed"
      />
    </div>
  );
}
