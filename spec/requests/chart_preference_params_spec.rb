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
    "a string" => { ichimoku_params: "senkou_b" },
    "a list" => { ichimoku_params: %w[60 30] },
    "a nested hash" => { ichimoku_params: { senkou_b: { value: "60" } } },
    "zero, below zero and a word" => { ichimoku_params: { tenkan: "0", kijun: "-5", senkou_b: "abc" } }
  }.each do |shape, body|
    context "with settings that are #{shape}" do
      it "saves the defaults" do
        patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"), params: body

        expect(response).to have_http_status(:see_other)
        expect(saved_params).to eq(defaults)
      end
    end
  end

  it "saves the submitted values" do
    patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"),
          params: { ichimoku_params: { senkou_b: "60" } }

    expect(saved_params).to eq(defaults.merge("senkou_b" => "60"))
  end

  it "draws the frame with them, for a symbol that needs encoding too", :aggregate_failures do
    index = create(:index, symbol: "^GSPC")
    patch chart_preference_update_params_instrument_path("^GSPC", kind: "ichimoku"), params: { ichimoku_params: { senkou_b: "60" } }
    follow_redirect!

    expect(response.parsed_body.at_css("#indicator_ichimoku_settings [name='ichimoku_params[senkou_b]']")["value"]).to eq("60")
    expect(user.chart_preferences.find_by(asset_id: index.id)).to be_nil
  end

  it "keeps what another indicator's form saves in the same instant", :aggregate_failures do
    preference = user.chart_preferences.sole
    preference.update!(enabled_indicators: preference.enabled_indicators + [{ "kind" => "sma", "position" => 1, "params" => { "periods" => [20] } }])
    allow(IndicatorConfig::REGISTRY[:ichimoku]).to receive(:resolve_params).and_wrap_original do |resolve, *submitted|
      preference.enabled_indicators.last["params"] = { "periods" => [20, 50] }
      preference.save!
      resolve.call(*submitted)
    end

    patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"), params: { ichimoku_params: { senkou_b: "60" } }
    expect(saved_params["senkou_b"]).to eq("60")
    expect(preference.reload.enabled_indicators.last["params"]).to eq("periods" => [20, 50])
  end

  it "draws them without saving once the member has signed out", :aggregate_failures do
    sign_out user
    patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"), params: { ichimoku_params: { senkou_b: "60" } }

    expect(response).to redirect_to(
      indicator_instrument_path(stock.symbol, kind: "ichimoku", ichimoku_enabled: "1",
                                              ichimoku_params: defaults.merge("senkou_b" => "60"))
    )
    expect(saved_params).to eq("tenkan" => "5")
  end

  context "with a form older than the session" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "draws them, saves nothing and leaves the member signed in", :aggregate_failures do
      get instrument_path(stock.symbol)
      patch chart_preference_update_params_instrument_path(stock.symbol, kind: "ichimoku"),
            params: { authenticity_token: "old", ichimoku_params: { senkou_b: "60" } }
      follow_redirect!

      expect(response.parsed_body.at_css("[name='ichimoku_params[senkou_b]']")["value"]).to eq("60")
      expect(saved_params).to eq("tenkan" => "5")
      get watchlist_path
      expect(response).to have_http_status(:ok)
    end

    it "still refuses to change the order of the indicators" do
      get instrument_path(stock.symbol)
      patch chart_preference_reorder_instrument_path(stock.symbol), params: { authenticity_token: "old", positions: %w[ichimoku] }

      expect(response).to redirect_to(new_user_session_path)
    end
  end

  it "keeps a member's page out of the browser's store, and not a guest's", :aggregate_failures do
    get instrument_path(stock.symbol)
    expect(response.headers["Cache-Control"]).to include("no-store")

    sign_out user
    get instrument_path(stock.symbol)
    expect(response.headers["Cache-Control"]).not_to include("no-store")
  end

  it "leaves a guest's settings to the page's address", :aggregate_failures do
    sign_out user
    get indicator_instrument_path(stock.symbol, kind: "ichimoku", ichimoku_enabled: "1")
    form = response.parsed_body.at_css("form[data-controller='auto-submit']")

    expect(form["method"]).to eq("get")
    expect(form["action"]).to eq(indicator_instrument_path(stock.symbol, kind: "ichimoku"))
  end
end
