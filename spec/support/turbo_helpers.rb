# frozen_string_literal: true

module TurboHelpers
  # The address changes before the page does, and Back pressed too early can leave the wrong page on screen.
  def wait_for_turbo
    page.execute_script(<<~JS)
      delete document.documentElement.dataset.loaded
      addEventListener("turbo:load", () => { document.documentElement.dataset.loaded = "" }, { once: true })
    JS
    yield
    expect(page).to have_css("html[data-loaded]")
  end
end

RSpec.configure { |config| config.include TurboHelpers, :js }
