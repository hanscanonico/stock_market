# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saving indicator settings" do
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:stock) { create(:stock, symbol: "AAPL") }
  let(:defaults) { { "tenkan" => "9", "kijun" => "26", "senkou_b" => "52" } }

  before do
    sign_in user
    user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
      { "kind" => "ichimoku", "position" => 0, "params" => { "tenkan" => "5" } }
    ])
  end

  def saved_params
    user.chart_preferences.find_by(asset_id: stock.id).enabled_indicators.first["params"]
  end

  {
    "missing" => {},
    "a string" => { indicator_params: "senkou_b" },
    "a list" => { indicator_params: %w[60 30] },
    "a nested hash" => { indicator_params: { senkou_b: { value: "60" } } }
  }.each do |shape, body|
    context "with indicator_params #{shape}" do
      it "saves the defaults" do
        patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"), params: body

        expect(response).to have_http_status(:ok)
        expect(saved_params).to eq(defaults)
      end
    end
  end

  it "saves the submitted values" do
    patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"),
          params: { indicator_params: { senkou_b: "60" } }

    expect(saved_params).to eq(defaults.merge("senkou_b" => "60"))
  end
end
