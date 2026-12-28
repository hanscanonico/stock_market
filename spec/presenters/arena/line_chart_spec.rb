# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LineChart do
  it "gives the days as dates, which the browser writes" do
    expect(described_class.payload([Date.new(2026, 12, 1)], [])).to eq(labels: ["2026-12-01"], datasets: [])
  end

  it "takes the days of a stored test as they are" do
    expect(described_class.payload(["2026-12-01"], [])).to eq(labels: ["2026-12-01"], datasets: [])
  end

  describe ".thinned" do
    def thinned(values, most:)
      lines = [{ label: "Mix", data: values }]
      described_class.thinned({ labels: (1..values.size).to_a, datasets: lines }, most: most)
    end

    it "keeps every nth day and the last one" do
      expect(thinned((101..108).to_a, most: 4)).to eq(labels: [1, 4, 7, 8], datasets: [{ label: "Mix", data: [101, 104, 107, 108] }])
    end

    it "gives a day without a value the newest one since the day before it", :aggregate_failures do
      expect(thinned([101, 102, nil, nil, nil, nil, 107, nil], most: 4)[:datasets].sole[:data]).to eq([101, 102, 107, nil])
      expect(thinned([nil, 102, 103, nil, nil, nil, 107, nil], most: 4)[:datasets].sole[:data]).to eq([nil, 103, 107, nil])
    end

    it "never keeps more days than there is room for", :aggregate_failures do
      kept = (1..40).map { |days| thinned((1..days).to_a, most: 10)[:labels] }

      expect(kept.map(&:last)).to eq((1..40).to_a)
      expect(kept.map(&:size)).to all(be <= 10)
    end

    it "takes a chart without any day as it is" do
      expect(thinned([], most: 10)).to eq(labels: [], datasets: [{ label: "Mix", data: [] }])
    end

    it "keeps all of a line that is short enough" do
      expect(thinned([101, nil, 103], most: 3)).to eq(labels: [1, 2, 3], datasets: [{ label: "Mix", data: [101, nil, 103] }])
    end
  end
end
