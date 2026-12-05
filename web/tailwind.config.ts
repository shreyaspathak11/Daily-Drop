import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./src/**/*.{js,ts,jsx,tsx,mdx}"],
  theme: {
    extend: {
      colors: {
        navy: {
          950: "#070B14",
          900: "#0B1120",
          800: "#131C31",
          700: "#1A2540",
        },
      },
      fontFamily: {
        sans: ["var(--font-plus-jakarta)", "system-ui", "sans-serif"],
        mono: ["var(--font-plus-jakarta)", "system-ui", "sans-serif"],
      },
      boxShadow: {
        glow: "0 0 24px rgba(56, 189, 248, 0.22)",
        "glow-purple": "0 0 28px rgba(139, 92, 246, 0.28)",
      },
    },
  },
  plugins: [],
};

export default config;

