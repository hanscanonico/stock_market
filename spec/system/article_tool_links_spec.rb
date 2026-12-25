# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides that lead to alerts and charts" do
  include ActiveSupport::Testing::TimeHelpers

  before { driven_by(:rack_test) }

  let(:alert_guides) do
    %w[best-technical-indicators bollinger-bands bull-vs-bear-market golden-cross-death-cross macd-indicator
       moving-averages-sma-vs-ema rsi-indicator technical-analysis-for-beginners vix-volatility-index
       volume-indicators-obv-mfi-cmf]
  end

  def read(guide, locale)
    visit article_path(slug: Article.find(guide).slug(locale), locale: (:fr if locale == :fr))
  end

  def alert_links = all(".article-content a[href*='alerts']").pluck(:href).grep(/stock-alerts\z|indicator_alerts/)

  def alert_links_by_guide(locale)
    alert_guides.index_with do |guide|
      read(guide, locale)
      alert_links
    end
  end

  def button = find(".article-cta a")

  it "sends a visitor to the page on alerts in the guide's language", :aggregate_failures do
    expect(alert_links_by_guide(:en).values).to all(eq(["/stock-alerts"]))
    expect(alert_links_by_guide(:fr).values).to all(eq(["/fr/stock-alerts"]))
  end

  it "sends a member to their own alerts from both languages", :aggregate_failures do
    login_as(create(:user), scope: :user)

    expect(alert_links_by_guide(:en).values).to all(eq(["/indicator_alerts"]))
    expect(alert_links_by_guide(:fr).values).to all(eq(["/indicator_alerts"]))
  end

  context "with a mouse, which loads a link before the click", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      read("rsi-indicator", :en)
    end

    { "a guide" => ["article", "indicator alerts page"], "the footer" => ["footer", "Stock alerts"] }.each do |place, (area, label)|
      it "opens a member's own alerts once signed in, from #{place}" do
        user = create(:user)
        within(area) do
          find_link(label).hover
          sleep 0.3 # Turbo loads a hovered link after 0.1 s
          click_link label
        end
        expect(page).to have_css("h1", text: I18n.t("stock_alerts.title"))
        within(".navbar") { click_link I18n.t("nav.sign_in") }
        fill_in "user[email]", with: user.email
        fill_in "user[password]", with: user.password
        within("main") { click_button I18n.t("nav.sign_in") }

        expect(page).to have_current_path(indicator_alerts_path)
      end
    end
  end

  context "with prices for the two yields" do
    before do
      { "^TNX" => 6.58, "^IRX" => 5.27 }.each do |symbol, rate|
        seed_asset_values(create(:interest_rate, symbol:), [Date.new(2000, 1, 3), Date.new(2000, 1, 4)]) { { close: rate } }
      end
    end

    it "opens the 10-year and the 3-month yield on one chart since 2000", :aggregate_failures do
      { en: "Compare the two yields on a chart", fr: "Comparer les deux taux sur un graphique" }.each do |locale, label|
        read("treasury-yields-and-the-yield-curve", locale)
        expect(button).to have_text(label, exact: true)
        expect(button[:rel]).to be_nil
        button.click

        expect(page).to have_css(".panel-title", text: /\^TNX (vs|et) \^IRX/)
        expect(page).to have_field("start_date", with: "2000-01-01")
      end
    end
  end

  context "with prices of the S&P 500" do
    before do
      travel_to Time.zone.local(2026, 12, 23, 12)
      seed_asset_values(create(:index, symbol: "^GSPC"), [Date.new(2021, 12, 20), Date.new(2026, 12, 21), Date.new(2026, 12, 22)])
    end

    it "opens its last five years with the average and the RSI the guide names", :aggregate_failures do
      { en: "Practice on the S&P 500 chart", fr: "S'exercer sur le graphique du S&P 500" }.each do |locale, label|
        read("technical-analysis-for-beginners", locale)
        expect(button).to have_text(label, exact: true)
        expect(button[:rel]).to eq("nofollow")
        button.click

        expect(page).to have_css(".returns-strip [aria-current]", text: /\A5 ?(Y|ans)/)
        expect(all("turbo-frame[id^='indicator_'][src]").map { |frame| CGI.unescape(frame[:src])[/\w+_periods.*?(?=&)/] })
          .to contain_exactly("sma_periods[]=200", "rsi_periods[]=14")
      end
    end
  end
end
