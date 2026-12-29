import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'],
  theme: {
    extend: {
      colors: {
        obsidian: '#09090B',
        charcoal: '#18181F',
        charcoalLight: '#22222B',
        gold: '#F5C451',
        goldMuted: '#D4AF37',
      },
    },
  },
  plugins: [],
};

export default config;
