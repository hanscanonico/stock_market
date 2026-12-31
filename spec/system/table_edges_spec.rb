# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The edge of a table wider than the page", :js do
  let(:guide) { "/articles/index-funds-vs-etfs-vs-mutual-funds" }
  let(:table) { find(".article-table-wrap") }

  before do
    accept_cookie_consent
    emulate_width(390)
    visit guide
    widen(table, 150)
  end

  # Selenium reuses one browser across examples, so neither the viewport nor the paper must leak.
  after do
    emulate_media("")
    clear_emulated_width
  end

  def emulate_media(media) = page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: media)

  # The mask fades over its last 24 pixels, and slides out of the table as the last column comes in.
  def have_faded_edge(slid: "100% 100%")
    match_style("mask-image" => /\Alinear-gradient\(to left, .+ 24px\)\z/, "mask-size" => slid)
  end

  def have_whole_edge = match_style("mask-image" => "none")

  def widen(table, hidden)
    table.execute_script("this.firstElementChild.style.width = `${this.clientWidth + #{hidden}}px`")
  end

  def scroll_to_share(share)
    table.execute_script("this.scrollLeft = (this.scrollWidth - this.clientWidth) * #{share}")
  end

  it "fades until the last column is in view", :aggregate_failures do
    expect(table).to have_faded_edge

    scroll_to_share(0.8)
    expect(table).to have_faded_edge

    scroll_to_share(0.93)
    expect(table).to have_faded_edge(slid: /\Acalc\(100% \+ (1\d|2[0-3])(\.\d+)?px\) 100%\z/)

    scroll_to_share(1)
    expect(table).to have_whole_edge

    scroll_to_share(0)
    expect(table).to have_faded_edge
  end

  it "stays whole for a table that fits, or is wider by a pixel", :aggregate_failures do
    visit "/market-dates"
    table = find(".period-table-container")
    expect(table).to have_whole_edge

    widen(table, 1)
    expect(table.evaluate_script("this.scrollWidth - this.clientWidth")).to eq(1)
    expect(table).to have_whole_edge

    widen(table, 30)
    expect(table).to have_faded_edge
  end

  it "leaves the ring of the keyboard's focus whole", :aggregate_failures do
    expect(table).to have_faded_edge

    table.execute_script("this.tabIndex = 0; this.focus({ focusVisible: true })")
    expect(table).to have_whole_edge
  end

  context "with a link in its last column" do
    let(:guide) { "/articles/asset-allocation-diversification" }
    let(:link) { find(".article-table-wrap a", text: "VTI", match: :first) }
    let(:table) { link.ancestor(".article-table-wrap") }

    it "doesn't fade while the link has the keyboard's focus", :aggregate_failures do
      expect(table).to have_faded_edge

      link.execute_script("this.focus({ focusVisible: true })")
      expect(table).to have_whole_edge
    end

    it "still fades while the link is pressed with the mouse", :aggregate_failures do
      page.driver.browser.action.click_and_hold(link.native).perform
      expect(link).to match_css(":focus")
      expect(table).to have_faded_edge
    ensure
      page.driver.browser.action.release.perform
    end
  end

  it "stays whole on paper", :aggregate_failures do
    expect(table).to have_faded_edge

    emulate_media("print")
    expect(table).to have_whole_edge
  end
end
