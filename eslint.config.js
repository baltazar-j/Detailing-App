import js from '@eslint/js';
import prettier from 'eslint-config-prettier';
import reactHooks from 'eslint-plugin-react-hooks';
import { reactRefresh } from 'eslint-plugin-react-refresh';
import { defineConfig, globalIgnores } from 'eslint/config';
import globals from 'globals';
import tseslint from 'typescript-eslint';

const supabaseImports = {
  group: ['@supabase/*'],
  message: 'Only src/data may talk to Supabase.',
};

export default defineConfig([
  globalIgnores(['dist', 'supabase']),
  js.configs.recommended,
  tseslint.configs.recommended,
  {
    files: ['src/**/*.{ts,tsx}'],
    extends: [reactHooks.configs.flat.recommended, reactRefresh.configs.vite()],
    languageOptions: { globals: globals.browser },
  },
  {
    files: ['src/**/*.{ts,tsx}'],
    ignores: ['src/data/**'],
    rules: {
      'no-restricted-imports': ['error', { patterns: [supabaseImports] }],
    },
  },
  {
    // Last, because this replaces the rule above for src/core.
    files: ['src/core/**/*.ts'],
    rules: {
      'no-restricted-imports': [
        'error',
        {
          patterns: [
            supabaseImports,
            {
              group: [
                'react',
                'react-dom',
                'react-dom/*',
                'node:*',
                '**/app/**',
                '**/data/**',
              ],
              message:
                'src/core is pure TypeScript: no React, Node, app or data imports.',
            },
          ],
        },
      ],
    },
  },
  prettier,
]);
