# frozen_string_literal: true

require "rails_helper"

# Screen readers choose their voice by it, and browsers whether to offer a translation.
RSpec.describe "The language that a page declares", :js do
  def html_language = page.evaluate_script("document.documentElement.lang")

  it "is its own after Back and Forward between two languages", :aggregate_failures do
    visit "/support"
    expect(html_language).to eq("en")

    click_on "Version française"
    expect(page).to have_current_path("/fr/support").and have_css("html[lang=fr]")

    page.go_back
    expect(page).to have_current_path("/support").and have_link("Version française").and have_css("html[lang=en]")

    page.go_forward
    expect(page).to have_current_path("/fr/support").and have_link("English version").and have_css("html[lang=fr]")
  end

  Rails.public_path.glob("*.html").each do |file|
    it "is on the body of #{file.basename} too, all that Turbo takes from an error page" do
      page = Nokogiri::HTML5(file.read)

      expect(page.at_css("body")["lang"]).to eq(page.at_css("html")["lang"])
    end
  end
end
