/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ['./src/**/*.js'],
  theme: {
    extend: {
      colors: { ink: '#1d1d1d', pink: { DEFAULT: '#e5195f', 600: '#c2104d' } },
      fontFamily: { sans: ['Montserrat', 'Inter', 'Segoe UI', 'Liberation Sans', 'Arial', 'sans-serif'] },
      keyframes: { marquee: { '0%': { transform: 'translateX(0)' }, '100%': { transform: 'translateX(-50%)' } } },
      animation: { marquee: 'marquee 60s linear infinite' },
    },
  },
  plugins: [],
};
