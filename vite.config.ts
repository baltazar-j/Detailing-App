import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import { loadEnv } from 'vite';
import { defineConfig } from 'vitest/config';

export default defineConfig(({ mode }) => {
  // Cloudflare sets WORKERS_CI. Fail there instead of deploying a blank page.
  if (process.env.WORKERS_CI) {
    const env = loadEnv(mode, process.cwd());
    for (const name of ['VITE_SUPABASE_URL', 'VITE_SUPABASE_PUBLISHABLE_KEY']) {
      if (!env[name]) {
        throw new Error(`Set the build variable ${name}. See docs/runbook.md.`);
      }
    }
  }
  return {
    plugins: [react(), tailwindcss()],
    test: { include: ['src/**/*.test.ts'] },
  };
});
