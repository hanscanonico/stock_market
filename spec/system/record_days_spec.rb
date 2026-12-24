# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Record days of a stock" do
  include ActiveSupport::Testing::TimeHelpers

  # 30 sessions at 100, a fall of 20%, 20 sessions at 80, a rise of 50%, a fall of 10%, then a close at 108.
  let(:closes) { ([100.0] * 30) + ([80.0] * 21) + [120.0, 108.0, 108.0] }
  let(:market_closes) { ([5000.0] * 30) + ([4900.0] * 21) + [4851.0, 4948.02, 4948.02] }
  let(:dates) { (Date.new(2026, 9, 1)..).lazy.select(&:on_weekday?).first(closes.size) }
  let(:fall) { dates[30] }
  let(:rise) { dates[51] }
  let(:second_fall) { dates[52] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 11, 14, 9))
    seed(create(:stock, symbol: "TSLA"), closes)
    seed(create(:index, symbol: "^GSPC"), market_closes)
  end

  def seed(asset, closes)
    seed_asset_values(asset, dates) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def rows(side) = find("table[aria-labelledby=#{side}], [aria-labelledby=#{side}] table").all("tbody tr").map { |row| row.all("th, td").map(&:text) }
  def day(date) = I18n.l(date, format: "%b %-d, %Y")

  it "opens from the days of the indexes and sets each day beside the market's", :aggregate_failures do
    visit "/best-and-worst-days"
    click_link "Tesla"

    expect(page).to have_current_path("/best-and-worst-days/TSLA")
    expect(page).to have_css("h1", text: "Tesla stock: its biggest one-day drops and gains")
    expect(page).to have_css("#record_days_summary", exact_text: "Its worst day was #{day(fall)} (−20.0%) and its best was #{day(rise)} (+50.0%). " \
                                                                 "The S&P 500 fell too on one of its 2 worst days.")
    expect(rows(:worst)).to eq([[day(fall), "−20.0%", "−2.0%", "+50.0%"], [day(second_fall), "−10.0%", "+2.0%", "—"]])
    expect(rows(:best)).to eq([[day(rise), "+50.0%", "−1.0%", "—"]])
  end

  it "leads from a day to what the other markets did", :aggregate_failures do
    visit "/best-and-worst-days/TSLA"
    within("#main-content, main", match: :first) { click_link day(fall), match: :first }

    expect(page).to have_current_path("/markets/#{fall.strftime('%Y/%m/%d')}")
    expect(page).to have_css("#market_headlines", text: "The S&P 500 fell 2.00%")
  end

  it "sets a stock of Paris beside the CAC 40, in French", :aggregate_failures do
    seed(create(:stock, symbol: "MC.PA", currency: "EUR"), closes)
    seed(create(:index, symbol: "^FCHI"), market_closes.map { |close| close + 3000 })
    visit "/fr/best-and-worst-days/MC.PA"

    expect(page).to have_css("h1", text: /\AAction LVMH.: ses plus fortes baisses et hausses en une séance\z/)
    expect(page).to have_css("th", text: "CAC 40")
    expect(page).to have_text(/Le CAC 40 a baissé aussi lors d'une de ses 2 pires séances\./)
    expect(rows(:worst).first).to match([I18n.l(fall, format: "%-d %b %Y", locale: :fr), /\A−20,0.%\z/, /\A−1,3.%\z/, /\A\+50,0.%\z/])
    expect(find("[aria-labelledby=worst]")).to have_no_link
  end

  it "says so if the market fell each time" do
    seed(create(:stock, symbol: "MSFT"), closes.first(52) + ([120.0] * 2))
    visit "/best-and-worst-days/MSFT"
    expect(page).to have_text("The S&P 500 fell too on each of its 1 worst days.")
  end

  it "has no page for another stock, or for one without prices", :aggregate_failures do
    seed(create(:stock, symbol: "TSN"), closes)

    %w[TSN AAPL tsla].each do |symbol|
      visit "/best-and-worst-days/#{symbol}"
      expect(page).to have_http_status(:not_found), symbol
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      %w[/best-and-worst-days/TSLA /fr/best-and-worst-days/TSLA].each do |path|
        emulate_width(320)
        visit path

        expect(page).to have_css("#record_days_summary")
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0]), path
      end
    end
  end
end
