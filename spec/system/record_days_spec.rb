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
    expect(page).to have_title("Tesla Stock: Biggest One-Day Drops and Gains Since 2026")
    expect(page).to have_css("link[rel=canonical][href$='/best-and-worst-days/TSLA']", visible: :all)
    expect(page).to have_text("From #{day(dates.first)} to #{day(dates.last)}.")
    expect(page).to have_css("#record_days_summary", exact_text: "Its worst day was #{day(fall)} (−20.0%) and its best was #{day(rise)} (+50.0%). " \
                                                                 "The S&P 500 fell too on one of the 2 worst days below.")
    expect(page).to have_text("Over the past 12 months, its worst day was #{day(fall)} (−20.0%) and its best was #{day(rise)} (+50.0%).")
    expect(page).to have_link("Tesla (TSLA): price and chart", href: "/instruments/TSLA")
    expect(rows(:worst)).to eq([[day(fall), "−20.0%", "−2.0%", "+50.0%"], [day(second_fall), "−10.0%", "+2.0%", "—"]])
    expect(rows(:best)).to eq([[day(rise), "+50.0%", "−1.0%", "—"]])
  end

  it "leads back to the indexes and on to the other stocks", :aggregate_failures do
    visit "/best-and-worst-days/TSLA"
    expect(page).to have_link("Apple", href: "/best-and-worst-days/AAPL").and have_no_link("Tesla", exact: true)

    click_link "← Best and worst days of the indexes"
    expect(page).to have_current_path("/best-and-worst-days")
  end

  it "doesn't count a day on which the market closed unchanged as a fall" do
    Asset.find_by_symbol("^GSPC").asset_values.find_by!(date: fall).update!(close: 5000.0)
    visit "/best-and-worst-days/TSLA"

    expect(page).to have_text("The S&P 500 fell on none of the 2 worst days below.")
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
    expect(page).to have_text(/Le CAC 40 a baissé aussi lors d'une des 2 baisses ci-dessous\./)
    expect(rows(:worst).first).to match([I18n.l(fall, format: "%-d %b %Y", locale: :fr), /\A−20,0.%\z/, /\A−1,3.%\z/, /\A\+50,0.%\z/])
    expect(find("[aria-labelledby=worst]")).to have_no_link
    expect(page).to have_text("Les cours sont ajustés des divisions d'actions et des dividendes.").and have_text("sur les 21 séances qui ont suivi")
    expect(page).to have_text("celles qui ne se sont jamais remises d'une telle baisse n'y figurent pas.").and have_text("Le premier jour de cotation ne compte pas")
  end

  it "says so if the market fell each time" do
    seed(create(:stock, symbol: "MSFT"), closes.first(52) + ([120.0] * 2))
    visit "/best-and-worst-days/MSFT"
    expect(page).to have_text("The S&P 500 fell too that day.")
  end

  it "leaves out the years in which a stock's adjusted price was a few cents", :aggregate_failures do
    netflix = create(:stock, symbol: "NFLX")
    seed_asset_values(netflix, [Date.new(2003, 3, 28), Date.new(2003, 3, 31)]) { |_date, i| { close: [0.09, 0.03][i] } }
    seed(netflix, closes)
    visit "/best-and-worst-days/NFLX"

    expect(page).to have_text("From #{day(dates.first)} to")
    expect(rows(:worst).map(&:first)).to eq([day(fall), day(second_fall)])
  end

  it "has no page for another stock, or for one without prices or that only rose", :aggregate_failures do
    seed(create(:stock, symbol: "TSN"), closes)
    seed(create(:stock, symbol: "NVDA"), closes.each_index.map { |i| 100.0 + i })

    %w[TSN AAPL NVDA tsla].each do |symbol|
      visit "/best-and-worst-days/#{symbol}"
      expect(page).to have_http_status(:not_found), symbol
    end
  end

  context "with a coin" do
    let(:days) { (Date.new(2026, 9, 12)..Date.new(2026, 11, 13)).to_a }
    let(:sunday) { Date.new(2026, 10, 4) }
    let(:monday) { Date.new(2026, 10, 5) }
    let(:thursday) { Date.new(2026, 11, 5) }

    # -20% on a Sunday, +50% on the Monday, and a month later a fall of 10%.
    before do
      coin = create(:crypto, symbol: "BTC-USD")
      prices = Array.new(22, 100.0) + [80.0] + Array.new(31, 120.0) + Array.new(9, 108.0)
      seed_asset_values(coin, days) { |_date, i| { close: prices[i] } }
      coin.refresh_price_cache!
    end

    it "counts its month in days, and gives no market on a Sunday", :aggregate_failures do
      visit "/best-and-worst-days"
      click_link "Bitcoin"

      expect(page).to have_current_path("/best-and-worst-days/BTC-USD")
      expect(page).to have_css("h1", exact_text: "Bitcoin: its biggest one-day drops and gains")
      expect(page).to have_title("Bitcoin: Biggest One-Day Drops and Gains Since 2026")
      expect(rows(:worst)).to eq([[day(sunday), "−20.0%", "—", "+50.0%"], [day(thursday), "−10.0%", "0.0%", "—"]])
      expect(rows(:best)).to eq([[day(monday), "+50.0%", "0.0%", "0.0%"]])
      expect(find("[aria-labelledby=worst]").all("a").map(&:text)).to eq([day(thursday)])
      expect(page).to have_text("over the 30 days that followed").and have_text("Our prices start on Sep 12, 2026")
      expect(page).to have_text("a dash means that New York was closed that day.").and have_text("Bitcoin is shown because it is well known today")
      expect(page).to have_css("meta[name=description][content^='The 10 worst and 10 best days of Bitcoin (BTC-USD) since 2026']", visible: :all)
    end

    it "leads to the other coin before the stocks, and opens from the page of the coin", :aggregate_failures do
      visit "/instruments/BTC-USD"
      click_link "Bitcoin: its biggest one-day drops and gains"

      expect(page).to have_current_path("/best-and-worst-days/BTC-USD")
      expect(find("h2", text: "The same for other stocks and coins").first("~ p").all("a").map(&:text).first(2)).to eq(%w[Ethereum Apple])
    end

    it "speaks of a crypto in French", :aggregate_failures do
      visit "/fr/best-and-worst-days/BTC-USD"

      expect(page).to have_css("h1", text: /\ABitcoin.: ses plus fortes baisses et hausses en un jour\z/)
      expect(page).to have_title("Bitcoin : plus fortes baisses et hausses en un jour")
      expect(page).to have_text("sur les 30 jours qui ont suivi").and have_text("Cette crypto figure ici")
      expect(page).to have_text("un tiret indique que la Bourse y était fermée ce jour-là.").and have_text("Nos cours commencent le 12 septembre 2026")
      expect(page).to have_no_text("action retrouve").and have_no_css("h1, h2, th, #record_days_summary", text: /séance/i)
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
