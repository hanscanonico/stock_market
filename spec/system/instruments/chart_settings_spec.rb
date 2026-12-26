# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The settings under an instrument's chart", :js do
  let(:days) { (1..60).map { |ago| ago.days.ago.to_date } }

  before do
    accept_cookie_consent
    seed_asset_values(create(:stock, symbol: "AAPL", currency: "USD"), days) { { close: 100.0 } }
    seed_asset_values(create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD"), days) { { close: 1.1 } }
  end

  def visit_with_settings_open
    visit instrument_path("AAPL")
    open_chart_settings
    expect(page).to have_css(".chart-settings .ts-control")
  end

  it "stand on one line of a wide screen, all as high as each other and as wide as what they hold", :aggregate_failures do
    visit_with_settings_open
    controls = all(".chart-settings :is(.ts-control, .form-input, select:not(.tomselected), .btn)", count: 5).map(&:rect)
    picker, from, to, = controls

    expect(controls.map { |control| [control.y, control.height].map(&:round) }.uniq.size).to eq(1)
    expect(picker.width).to be_within(1).of(320)
    expect([from, to].map(&:width)).to all(be < 200)
  end

  describe "on a phone" do
    before { emulate_width(360) }
    after { clear_emulated_width }

    it "show both dates whole, one beside the other", :aggregate_failures do
      visit_with_settings_open
      dates = %w[start_date end_date].map { |field| find_field(field) }

      # Chrome's calendar button is 1.34em wide.
      expect(dates.flat_map { |date| cut_texts(date, ["mm/dd/yyyy"], kept: 1.34) }).to be_empty
      expect(dates.map { it.rect.y }.uniq.size).to eq(1)
    end
  end

  it "leave the keyboard on the button above the chart as they fold behind a date cleared", :aggregate_failures do
    visit instrument_path("AAPL", start_date: days[40])
    fill_in "start_date", with: ""
    wait_for_turbo { find_button("Apply").send_keys(:enter) }

    expect(page).to have_no_field("start_date")
    expect(page).to have_css(".chart-actions button:focus", text: "Compare")
  end
end
