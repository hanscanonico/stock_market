# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Tables of the statistics on a phone", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:pages) { %w[/january-barometer /presidential-cycle /record-highs /returns-by-month /cac-40-elections /bear-markets] }
  let(:hidden) do
    "[...document.querySelectorAll('.period-table-container')].map((table) => table.scrollWidth - table.clientWidth)"
  end

  # Up for four years, then down by a third in one, so that every table has its rows.
  def seed_history(symbol)
    sessions = (Date.new(1991, 1, 1)..Date.new(2026, 12, 1)).select(&:on_weekday?)
    close = 1000.0
    seed_asset_values(create(:index, symbol: symbol), sessions) { |date, _i| { close: close *= (date.year % 5).zero? ? 0.9984 : 1.0007 } }
  end

  before { travel_to(Date.new(2026, 12, 2)) }

  after { clear_emulated_width }

  it "show all their columns, in both languages", :aggregate_failures do
    %w[^GSPC ^FCHI].each { |symbol| seed_history(symbol) }
    emulate_width(390)

    pages.flat_map { |page_path| [page_path, "/fr#{page_path}"] }.each do |page_path|
      visit page_path
      expect(page.evaluate_script(hidden)).to be_present.and(all(be_zero)), page_path
    end
  end
end
