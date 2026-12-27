# frozen_string_literal: true

# Where an element stands under the bar that stays at the top of the page.
module UnderTheNavbar
  # Read once the page is loaded and has kept still for a tenth of a second: a link to a place in it slides there.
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

  # Every place that the page stands at in the two seconds after +script+.
  def places_on_the_way(script)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const places = new Set()
      const until = performance.now() + 2000
      const look = () => {
        places.add(Math.round(window.scrollY))
        performance.now() < until ? requestAnimationFrame(look) : done([...places])
      }
      #{script}
      look()
    JS
  end

  def space_under_the_bar(element)
    at_rest("#{element}.getBoundingClientRect().top - document.querySelector('.navbar-bar').getBoundingClientRect().bottom")
  end
end
