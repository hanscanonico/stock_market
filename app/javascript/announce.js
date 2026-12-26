// Screen readers read what changes in a region that they know, and nothing of one that comes with its text.
const LONG_ENOUGH_TO_BE_KNOWN = 100
const LONG_ENOUGH_TO_BE_READ = 5 * 1000
let waiting = []
let timer

const announcements = () => document.getElementById("announcements")

// A copy of the page, Turbo's or the browser's, would bring the sentence back and keep it from being read again. What
// waits is about the page that is left.
for (const leaving of ["turbo:before-cache", "pagehide"]) addEventListener(leaving, forget)

function forget() {
  clearTimeout(timer)
  waiting = []
  announcements()?.replaceChildren()
}

// Has screen readers read a text that nothing on the page moves the focus to. Two prices can stop at once.
export function announce(text) {
  if (!waiting.includes(text)) waiting.push(text)
  clearTimeout(timer)
  timer = setTimeout(say, LONG_ENOUGH_TO_BE_KNOWN)
}

function say() {
  const text = waiting.join(" ")
  waiting = []
  const region = announcements()
  if (region && region.textContent !== text) region.textContent = text
  timer = setTimeout(forget, LONG_ENOUGH_TO_BE_READ)
}
