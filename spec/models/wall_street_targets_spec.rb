# frozen_string_literal: true

require "rails_helper"

RSpec.describe WallStreetTargets do
  it "links every figure to an article that a reader can open, with its date", :aggregate_failures do
    expect(described_class::SOURCES.values.map(&:url)).to all(start_with("https://"))
    expect(described_class::SOURCES.values.map(&:published_on)).to all(be_a(Date))
    expect(described_class::SOURCES.values.map(&:publisher)).to all(be_present)
    expect(described_class::FILE.fetch("sources").keys).to match_array(used_sources)
  end

  it "keeps only forecasts made before their year began" do
    made = described_class::SURVEYS.map { |survey| survey.as_of || survey.sources.first.published_on } +
           described_class::OUTLOOKS.flat_map { |outlook| outlook.targets.map { |target| target.source.published_on } }
    years = described_class::SURVEYS.map(&:year) + described_class::OUTLOOKS.flat_map { |outlook| [outlook.year] * outlook.targets.size }

    expect(made.zip(years)).to all(satisfy { |date, year| date < Date.new(year, 1, 1) })
  end

  it "dates each revision after the target that it changes" do
    targets = described_class::OUTLOOKS.flat_map(&:targets).select(&:revision)

    expect(targets).to all(satisfy { |target| target.revision.source.published_on > target.source.published_on })
  end

  it "names who averaged the banks' targets for a figure that isn't Bloomberg's survey" do
    expect(described_class::SURVEYS.filter_map(&:banks_by)).to eq(["Fortune"])
  end

  it "takes a year's survey over its outlook, oldest first" do
    merged = described_class.merge([forecast(2027, 8_500, outlook: true)], [forecast(2027, 8_000), forecast(2026, 7_000)])

    expect(merged.map { |forecast| [forecast.year, forecast.level] }).to eq([[2026, 7_000], [2027, 8_000]])
  end

  def forecast(year, level, outlook: false)
    described_class::Forecast.new(year: year, level: level, as_of: nil, count: nil, banks_by: nil, sources: [], outlook: outlook)
  end

  def used_sources
    (described_class::FILE.fetch("surveys").values.pluck("source") +
      described_class::FILE.fetch("outlooks").values.flatten.flat_map { |target| [target["source"], target.dig("revision", "source")] }.compact).uniq
  end
end
