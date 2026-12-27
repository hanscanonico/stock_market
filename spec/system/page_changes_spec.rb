# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Going from place to place", :js do
  include UnderTheNavbar

  before { visit market_statistics_path }

  def scroll_y = page.evaluate_script("Math.round(window.scrollY)")

  it "opens a page at its top, and goes back to the place that was left, without sliding there", :aggregate_failures do
    link = find("main").find_link("Days of 1%, 2% or more")
    page.scroll_to(link, align: :center)
    left_at = scroll_y
    expect(left_at).to be > 1000

    wait_for_turbo { link.click }
    expect(scroll_y).to eq(0)

    wait_for_turbo { page.go_back }
    expect(scroll_y).to be_within(5).of(left_at)
  end

  describe "a link to a place in the same page" do
    def positions_on_the_way
      page.evaluate_async_script(<<~JS)
        const done = arguments[0]
        const seen = new Set()
        const until = performance.now() + 2000
        const look = () => {
          seen.add(Math.round(window.scrollY))
          performance.now() < until ? requestAnimationFrame(look) : done([...seen])
        }
        document.querySelector("a[href='#falls']").click()
        look()
      JS
    end

    it "slides to it", :aggregate_failures do
      expect(positions_on_the_way.size).to be > 2
      expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
    end

    context "with less motion asked for" do
      before { emulate_motion("reduce") }
      after { emulate_motion("") }

      def emulate_motion(value)
        page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [{ name: "prefers-reduced-motion", value: }])
      end

      it "jumps to it", :aggregate_failures do
        expect(positions_on_the_way.size).to be <= 2
        expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
      end
    end
  end
end
