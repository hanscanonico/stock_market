# frozen_string_literal: true

# Where an element stands under the bar that stays at the top of the page.
module UnderTheNavbar
  # A link to a place in the page slides there: read once it is loaded and has kept still for a tenth of a second.
  def at_rest(script)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      let last = -1, still = 0
      const timer = setInterval(() => {
        still = window.scrollY === last ? still + 1 : 0
        last = window.scrollY
        if (still < 5 || document.readyState !== "complete") return
        clearInterval(timer)
        done(#{script})
      }, 20)
    JS
  end

  def space_under_the_bar(element)
    at_rest("#{element}.getBoundingClientRect().top - document.querySelector('.navbar-bar').getBoundingClientRect().bottom")
  end
end
