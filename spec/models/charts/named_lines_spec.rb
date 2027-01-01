# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::NamedLines do
  subject(:chart) { described_class.new(window: 4, lines: lines, chosen: "2026") }

  let(:lines) do
    { "1994" => [1, 1.1, 1.2, 1.3, 1.4], "1997" => [1, 1.1, 1.2, 1.3, 1.41], "1999" => [1, 0.9, 0.8, 0.7, 0.5],
      "2015" => [1, 1, 1, 1, 1, 3], "2026" => [1, 0.95, 0.9] }
  end

  def ends = chart.ends.to_h { [it.name, it.down] }

  it "draws each earlier line across the window, and the one chosen as far as it goes", :aggregate_failures do
    expect(chart.others).to all(match(/\AM0.0,[\d.]+L25.0,.*L100.0,[\d.]+\z/))
    expect(chart.others.size).to eq(4)
    expect(chart.chosen).to match(/\AM0.0,[\d.]+L25.0,[\d.]+L50.0,[\d.]+\z/)
  end

  it "sizes the box to every line within the window", :aggregate_failures do
    heights = chart.levels.to_h { [it.value, it.height] }

    expect(heights.values).to all(be_between(0, 100))
    expect(heights.keys).to include(0.5, 1)
    expect(heights.keys.max).to be < 3
  end

  it "names each line drawn to the end at its height, apart enough not to cover another", :aggregate_failures do
    expect(chart.ends.map(&:name)).to eq(%w[1997 1994 2015 1999])
    expect(ends.fetch("1994") - ends.fetch("1997")).to eq(described_class::NAME_GAP)
    expect(ends.fetch("1999")).to eq(100.0)
    expect(chart.ends.map(&:chosen).uniq).to eq([false])
  end

  it "names the one chosen too once it reaches the end" do
    lines["2026"] = [1, 1, 1, 1, 0.99]

    expect(chart.ends.find(&:chosen).name).to eq("2026")
  end

  context "without a line chosen" do
    subject(:chart) { described_class.new(window: 4, lines: lines.except("2026")) }

    it "draws every line alike and reads each session of the window", :aggregate_failures do
      expect([chart.chosen?, chart.chosen, chart.other_count]).to eq([false, nil, 4])
      expect(chart.ends.map(&:chosen).uniq).to eq([false])
      expect(chart.readings.map { [it.session, it.chosen] }).to eq([[0, nil], [1, nil], [2, nil], [3, nil], [4, nil]])
      expect(chart.readings.last.middle).to eq(1.2)
    end
  end

  it "names no line a session short of the end" do
    lines["2026"] = [1, 1, 1, 0.99]

    expect(chart.ends.map(&:name)).not_to include("2026")
  end

  it "moves each of several names ending together down from the one above it", :aggregate_failures do
    lines.merge!("2001" => [1, 1.1, 1.2, 1.3, 1.2], "2007" => [1, 1.1, 1.2, 1.3, 1.2], "2019" => [1, 1.1, 1.2, 1.3, 1.2])

    expect(ends).to eq("1997" => 0.0, "1994" => 7.0, "2001" => 15.6, "2007" => 22.6, "2019" => 29.6, "2015" => 36.6,
                       "1999" => 100.0)
  end

  it "moves several names ending at the bottom up from the one below it" do
    lines.merge!("2001" => [1, 0.9, 0.8, 0.7, 0.5], "2007" => [1, 0.9, 0.8, 0.7, 0.5])

    expect(chart.ends.last(3).map(&:down)).to eq([86.0, 93.0, 100.0])
  end

  context "when the lowest end at its bottom" do
    it "keeps the names in the box", :aggregate_failures do
      lines["2015"] = [1, 0.6, 0.55, 0.52, 0.51]

      expect(ends.fetch("1999")).to eq(100.0)
      expect(ends.fetch("1999") - ends.fetch("2015")).to eq(described_class::NAME_GAP)
    end
  end
end
