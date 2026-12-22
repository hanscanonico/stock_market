# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Routes for pieces of an instrument page" do
  prefixes = { "" => {}, "/fr" => { locale: "fr" } }

  { "BRK.B" => "BRK.B", "CL=F" => "CL=F", "%5EGSPC" => "^GSPC", "CL%3DF" => "CL=F" }.each do |segment, symbol|
    prefixes.each do |prefix, locale|
      describe "#{prefix}/instruments/#{segment}" do
        it "routes the indicator controls to the chart preference" do
          base = "#{prefix}/instruments/#{segment}/chart_preference"
          action = ->(name, **extra) { route_to("user_chart_preferences##{name}", symbol:, **locale, **extra) }

          expect(post: "#{base}/indicators").to action.call("add_indicator")
          expect(patch: "#{base}/indicators/rsi").to action.call("update_params", kind: "rsi")
          expect(delete: "#{base}/indicators/rsi").to action.call("remove_indicator", kind: "rsi")
          expect(patch: "#{base}/reorder").to action.call("reorder")
        end
      end
    end
  end

  it "keeps asset_options ahead of the instrument page in both languages", :aggregate_failures do
    expect(get: "/instruments/asset_options").to route_to("assets#asset_options")
    expect(get: "/fr/instruments/asset_options").to route_to("assets#asset_options", locale: "fr")
    expect(get: "/fr/instruments/asset_options.json").to route_to("assets#asset_options", locale: "fr", format: "json")
    expect(get: "/fr/investment_simulations/asset_options")
      .to route_to("investment_simulations#asset_options", locale: "fr")
  end

  it "rejects an unknown indicator kind" do
    expect(delete: "/fr/instruments/AAPL/chart_preference/indicators/nope").not_to be_routable
  end
end
