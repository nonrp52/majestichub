/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ['./server.js', './src/**/*.js'],
  theme: {
    extend: {
      colors: { ink: '#0e1420', pink: { DEFAULT: '#ff6193', 600: '#b71047', 700: '#98103d' } },
      fontFamily: { sans: ['Segoe UI', 'Liberation Sans', 'Arial', 'sans-serif'] },
      keyframes: { marquee: { '0%': { transform: 'translateX(0)' }, '100%': { transform: 'translateX(-50%)' } } },
      animation: { marquee: 'marquee 60s linear infinite' },
    },
  },
  plugins: [],
};
