# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The names of indexes in headings", :js do
  let(:lines_of_names) do
    "[...document.querySelectorAll('h1 .nowrap')].map((name) => [name.textContent, name.getClientRects().length])"
  end

  after { clear_emulated_width }

  it "stay on one line of a phone, on the pages of figures and in the guides", :aggregate_failures do
    pages = { "/winning-and-losing-streaks" => ["S&P 500", "CAC 40"], "/fr/bear-markets" => ["CAC 40", "S&P 500"],
              "/articles/msci-world-vs-sp-500" => ["MSCI World", "S&P 500"] }
    [320, 390].each do |width|
      emulate_width(width)
      pages.each do |page_path, names|
        visit page_path

        expect(page.evaluate_script(lines_of_names)).to eq(names.map { |name| [name, 1] }), "#{page_path} at #{width} px"
      end
    end
  end
end
