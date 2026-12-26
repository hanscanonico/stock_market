# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The pages to read next", :js do
  def columns_of_links
    page.evaluate_script("new Set([...document.querySelectorAll('.see-also li')].map((link) => Math.round(link.getBoundingClientRect().left))).size")
  end

  it "stand in columns under a title of their own, in one column on a phone", :aggregate_failures do
    visit "/stocks/semiconductors"
    expect(page).to have_css(".see-also h2", text: "Other groups")
    expect(page).to have_css(".see-also li", minimum: 20)
    expect(columns_of_links).to eq(4)

    emulate_width(390)
    expect(columns_of_links).to eq(1)
  ensure
    clear_emulated_width
  end

  it "have a title in the language of the page", :aggregate_failures do
    { "/sp-500-sectors" => "See also", "/fr/sp-500-sectors" => "Voir aussi" }.each do |path, title|
      visit path

      expect(find("main .see-also")).to have_css("h2", text: title).and have_link(count: 6)
    end
  end
end
