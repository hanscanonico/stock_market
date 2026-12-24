# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Chart library" do
  let(:asset) { create(:stock, symbol: "EA") }

  def preloaded(html) = Nokogiri::HTML5.fragment(html).css("link[rel=modulepreload]").pluck("href")

  def library
    get about_path
    imports = JSON.parse(response.parsed_body.at_css("script[type=importmap]").text)["imports"]
    imports.values_at("chart.js", "chartjs-plugin-zoom")
  end

  it "is not downloaded ahead on a page without a chart", :aggregate_failures do
    files = library

    expect(files).to all(match(%r{\A/assets/chart}))
    expect(preloaded(response.body)).to be_present
    expect(preloaded(response.body) & files).to be_empty
  end

  it "is downloaded ahead on an instrument's page" do
    create(:stock_value, asset: asset, date: Date.new(2026, 8, 7))
    files = library

    get instrument_path("EA")

    expect(preloaded(response.body)).to include(*files)
  end

  it "is downloaded ahead with a chart of the Arena" do
    chart = ApplicationController.render(partial: "arena/line_chart", locals: { data: {}, options: {}, label: "Value" })

    expect(preloaded(chart)).to match_array(library)
  end
end
