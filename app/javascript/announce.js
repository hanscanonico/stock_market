const LONG_ENOUGH_TO_BE_READ = 5 * 1000
let clearing

const announcements = () => document.getElementById("announcements")

// A copy of the page, Turbo's or the browser's, would bring the sentence back and keep it from being read again.
for (const leaving of ["turbo:before-cache", "pagehide"]) {
  addEventListener(leaving, () => announcements()?.replaceChildren())
}

// Has screen readers read a text that nothing on the page moves the focus to. Two prices can stop at once.
export function announce(text) {
  const region = announcements()
  if (!region || region.textContent === text) return

  clearTimeout(clearing)
  region.textContent = text
  clearing = setTimeout(() => { region.textContent = "" }, LONG_ENOUGH_TO_BE_READ)
}
