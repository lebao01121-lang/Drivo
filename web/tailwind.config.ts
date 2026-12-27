import type { Config } from 'tailwindcss';

const config: Config = {
  content: [
    './src/pages/**/*.{js,ts,jsx,tsx,mdx}',
    './src/components/**/*.{js,ts,jsx,tsx,mdx}',
    './src/app/**/*.{js,ts,jsx,tsx,mdx}',
  ],
  theme: {
    extend: {
      colors: {
        drivo: {
          // Canonical DRIVO Brand Identity Tokens
          teal: '#00A9C6',
          tealDark: '#008BA3',
          tealSoft: '#E0F4F8',
          navy: '#0F2336',
          navyLight: '#1B3654',
          green: '#10B981',
          greenDark: '#059669',
          greenSoft: '#F2FBF7',
          ice: '#E4F5F8',
          surface: '#F8FAFC',
          border: '#E2E8F0',

          // Backward-compatible legacy keys aliased cleanly to DRIVO Brand Identity
          emerald: '#059669',
          emeraldDark: '#047857',
          emeraldSoft: '#F2FBF7',
          blue: '#008BA3',
          blueDark: '#083A4F',
          blueSoft: '#E0F4F8',
          danger: '#DC2626',
          dangerSoft: '#FEF2F2',
          amber: '#D97706',
          amberSoft: '#FEF3C7',
          slate: '#0F2336',
        },
      },
      fontFamily: {
        sans: [
          'Segoe UI',
          'Roboto',
          'Helvetica Neue',
          'Arial',
          'system-ui',
          'sans-serif',
        ],
        mono: [
          'Cascadia Code',
          'Consolas',
          'ui-monospace',
          'SFMono-Regular',
          'monospace',
        ],
      },
    },
  },
  plugins: [],
};

export default config;
