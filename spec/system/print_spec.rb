# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A page on paper", :js do
  # Selenium reuses one browser across examples, so the paper must not leak.
  after { emulate_media("") }

  def emulate_media(media) = page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: media)

  it "keeps the content and the site's name, without what only a screen can use", :aggregate_failures do
    visit "/articles/bitcoin-halving"
    expect(page).to have_css(".cookie-banner").and have_css("#navbar-links").and have_css(".footer-nav")

    emulate_media("print")

    [".cookie-banner", ".skip-link", "#navbar-links", ".navbar-auth", ".footer-nav", ".site-pitch", ".back-link", ".on-this-page"].each do |css|
      expect(page).to have_no_css(css)
    end
    expect(page).to have_css(".navbar-logo").and have_css("h1").and have_css(".article-table").and have_css(".footer-copyright")
  end
end
