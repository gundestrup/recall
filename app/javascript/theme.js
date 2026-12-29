// Sets the theme before the first paint, so a dark page never flashes light.
// A classic script in <head>, not a module: modules run after the page is parsed.
(() => {
  const systemDark = window.matchMedia("(prefers-color-scheme: dark)")

  const applyTheme = () => {
    const saved = localStorage.getItem("theme")
    const system = systemDark.matches ? "dark" : "light"
    document.documentElement.dataset.theme = ["dark", "light"].includes(saved) ? saved : system
  }

  applyTheme()
  systemDark.addEventListener("change", applyTheme)
})()
