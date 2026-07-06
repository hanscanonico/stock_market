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
    seed_asset_values(stock, dates) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % high_mod), low: 145.0 + (i % low_mod) }
    end

    login_as(user, scope: :user)
  end

  it "hides the pane until the indicator is enabled, then renders its canvas", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    expect(page).to have_css(".#{pane_class}-pane[hidden]", visible: :hidden)

    visit instrument_path(:symbol => stock.symbol, enable_param => enable_value)
    expect(page).to have_css(".#{pane_class}-pane:not([hidden])")
    expect(page).to have_css(".#{pane_class}-pane canvas[data-#{pane_class}-chart-target='canvas']", visible: :all)
  end
end
