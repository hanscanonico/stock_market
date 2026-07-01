# frozen_string_literal: true

# Shared contract for the ~30 indicator chart panes on the instrument page: hidden
# when the indicator isn't enabled, visible with a canvas once it is. See
# spec/system/indicator_chart_panes_spec.rb for the data table driving this.
RSpec.shared_examples "an indicator chart pane" do |pane:, enable_param:, enable_value:,
                                                      weeks_ago: 25, count: 60,
                                                      high_mod: 10, low_mod: 10|
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  pane_class = pane.to_s.dasherize

  before do
    dates = (weeks_ago.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(count)
    now = Time.current
    rows = dates.each_with_index.map do |d, i|
      {
        asset_id: stock.id,
        date: d,
        close: 150.0 + (i % 10),
        open: 149.0,
        high: 155.0 + (i % high_mod),
        low: 145.0 + (i % low_mod),
        volume: 1_000_000,
        dividends: 0.0,
        stock_splits: 0.0,
        created_at: now,
        updated_at: now
      }
    end
    # rubocop:disable Rails/SkipsModelValidations
    Assets::Value.insert_all(rows)
    # rubocop:enable Rails/SkipsModelValidations
    Asset.reset_counters(stock.id, :asset_values)
    stock.refresh_price_cache!

    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  context "with the indicator disabled" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the pane hidden" do
      expect(page).to have_css(".#{pane_class}-pane[hidden]", visible: :hidden)
    end
  end

  context "with the indicator enabled" do
    before { visit instrument_path(:symbol => stock.symbol, enable_param => enable_value) }

    it "makes the pane visible after datasets are dispatched" do
      expect(page).to have_css(".#{pane_class}-pane:not([hidden])")
    end

    it "renders a canvas inside the pane" do
      expect(page).to have_css(".#{pane_class}-pane canvas[data-#{pane_class}-chart-target='canvas']", visible: :all)
    end
  end
end
