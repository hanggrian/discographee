/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ["index.html", "./node_modules/flowbite/**/*.js"],
  theme: {
    extend: {
      colors: {
        primary: { "50": "#eff6ff", "100": "#dbeafe", "200": "#bfdbfe", "300": "#93c5fd", "400": "#60a5fa", "500": "#3b82f6", "600": "#2563eb", "700": "#1d4ed8", "800": "#1e40af", "900": "#1e3a8a" },
        // Dark yellow from the GTK MAX quality badge (light mode).
        accent: { "100": "#f9f2d2", "300": "#d8cd9d", "400": "#c9b65e", "500": "#c2a938", "600": "#b29b31", "700": "#9e8a2e", "800": "#7d6d22" }
      }
    },
  },
  plugins: [
    require('flowbite/plugin')
  ],
}
