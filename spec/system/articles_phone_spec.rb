# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides on a phone", :js do
  before { accept_cookie_consent }

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  it "fit a 320 px screen, even with the longest button", :aggregate_failures do
    emulate_width(320)

    %w[/articles/nasdaq-100-historical-returns /fr/articles/performance-nasdaq-100-historique].each do |path|
      visit path

      expect(page).to have_css(".article-cta .btn")
      expect(overflow).to eq(0), path
    end
  end
end
