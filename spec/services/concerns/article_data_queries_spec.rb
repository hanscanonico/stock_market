# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArticleDataQueries do
  it "names a cached series in the language of the page that reads it", :aggregate_failures do
    series = Marshal.load(Marshal.dump(described_class::Series.new(symbol: "GC=F", name: "Gold", currency: "USD")))

    expect(series.name).to eq("Gold")
    expect(I18n.with_locale(:fr) { series.name }).to eq("Or")
  end
end
