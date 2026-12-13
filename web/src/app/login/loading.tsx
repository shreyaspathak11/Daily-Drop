import { DropLoader } from "@/components/pwa/drop-loader";

export default function LoginLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center px-6">
      <DropLoader
        label="Preparing sign-in..."
        sublabel="Connecting your Daily Drop profile"
      />
    </div>
  );
}
