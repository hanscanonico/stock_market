# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Then and now" do
  # A slow rise with waves, from 1993 to yesterday.
  def seed_nasdaq
    sessions = (Date.new(1993, 1, 4)...Date.current).select(&:on_weekday?)
    closes = sessions.each_index.map { |i| (100 * (1.0003**i) * (1 + (0.1 * Math.sin(i / 60.0)))).round(4) }
    seed_asset_values(create(:index, symbol: "^IXIC", name: "NASDAQ Composite", last_synced_at: Time.current), sessions) do |_date, i|
      { open: closes[i], close: closes[i] }
    end
  end

  def cells(id) = all("##{id} tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish } }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed_nasdaq
    end

    it "lays the AI boom over the dot-com bubble, and says how often other months looked as alike", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Then and now" }
      click_link "The AI boom and the dot-com bubble"

      expect(page).to have_css("h1", text: "The AI boom and the dot-com bubble")
      expect(find_by_id("then_and_now_headline")).to have_text(
        /\A[\d,]+ sessions after ChatGPT came out, on November 30, 2022, the NASDAQ Composite was (up|down) \d+%\. At the same point after Netscape's first day on the market, on August 9, 1995, it was (up|down) \d+%\./
      )
      expect(page).to have_css(".session-chart path.session-chart-newer")
      expect(page).to have_css(".session-chart path.session-chart-after")
      expect(cells("then_and_now_table").map(&:first).first(4)).to eq(%w[250 500 750 1,000])
      expect(find_by_id("then_and_now_likeness")).to have_text(/\AOver their [\d,]+ sessions side by side, the two lines have a likeness of -?\d\.\d\d\./)
      expect(page).to have_text("The likeness measures the shape, not the size.")
      expect(page).to have_text(/It is not a forecast: nothing here says what comes after #{Regexp.escape(I18n.l(Date.current.prev_weekday, format: :long))}\./)
      expect(page).to have_text("The starting days were chosen afterwards")
    end

    it "lays the visitor's own pair over each other, from the form and from its link", :aggregate_failures do
      visit "/then-and-now"
      select "NASDAQ Composite (^IXIC)", from: "Asset"
      fill_in "One starting day", with: "2001-01-06"
      fill_in "The other starting day", with: "2010-03-01"
      click_button "Lay them over each other"

      expect(page).to have_css("h2", text: "NASDAQ Composite from March 1, 2010 and from January 8, 2001")
      expect(find_by_id("then_and_now_headline")).to have_text(/\A[\d,]+ sessions after March 1, 2010, the NASDAQ Composite was (up|down) \d+%\. At the same point after January 8, 2001, it was/)
      expect(page).to have_css("meta[name=robots][content=noindex]", visible: :hidden)

      address = current_url
      visit "/then-and-now"
      visit address
      expect(page).to have_css("#then_and_now_table tbody tr")
      expect(page).to have_css(".session-chart svg path", minimum: 2)
    end

    it "says what is wrong with a pair it can't draw" do
      visit "/then-and-now?symbol=%5EIXIC&start=2010-03-01&other=1980-01-01"

      expect(find(".form-error")).to have_text("The closes of NASDAQ Composite start on January 4, 1993: choose a later day.")
    end

    it "speaks French", :aggregate_failures do
      visit "/fr/then-and-now/ai-boom-vs-dot-com-bubble"

      expect(page).to have_css("h1", text: "Le boom de l'IA et la bulle internet")
      expect(find_by_id("then_and_now_headline")).to have_text(
        /\A[\d\p{Zs}]+ séances après la sortie de ChatGPT, le 30 novembre 2022, le NASDAQ Composite était en (hausse|baisse) de \d+\p{Zs}%\. Au même stade après le premier jour de Netscape en bourse, le 9 août 1995, le NASDAQ Composite était en (hausse|baisse) de \d+\p{Zs}%\./
      )
      expect(page).to have_text("La ressemblance mesure la forme, pas l'ampleur.")
    end
  end

  it "fits a small phone in French, and reads the chart under the finger", :aggregate_failures, :js do
    seed_nasdaq
    accept_cookie_consent
    emulate_width(320)
    visit "/fr/then-and-now/stock-market-vs-1987"
    expect(page).to have_css("h1", text: "Le S&P 500 aujourd'hui et avant le sommet de 1987")
    expect(page).to have_text(I18n.t("movers.no_prices", locale: :fr))
    visit "/fr/then-and-now/ai-boom-vs-dot-com-bubble"

    expect(page).to have_css(".session-chart svg")
    expect(page_overflow).to eq(0)
    find(".session-chart .chart-reader").click
    expect(page).to have_css(".session-chart [data-chart-reading-target=reading]", text: /\ASéance [\d\p{Zs}]+ · Depuis ChatGPT/)
  ensure
    clear_emulated_width
  end
end
