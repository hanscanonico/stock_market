# frozen_string_literal: true

require "rails_helper"

RSpec.describe BarRescale do
  let(:rescale) do
    described_class.new(from: nil, through: Date.new(2016, 7, 1), factor: 2.to_d,
                        volume_factor: 0.5.to_d, jump_on: Date.new(2016, 7, 5), jump: 1.6.to_d)
  end
  let(:rows) do
    [bar(Date.new(2016, 6, 30), 40.0), bar(Date.new(2016, 7, 1), 50.0), bar(Date.new(2016, 7, 5), 80.0),
     bar(Date.new(2016, 7, 6), 81.0)]
  end

  before { stub_const("BarRescale::REGISTRY", { "SPUN" => [rescale] }) }

  def bar(date, close) = { date: date, open: close, high: close + 1, low: close - 1, close: close, volume: 1_000 }

  def closes(list) = list.map { |row| row[:close] }

  it "rescales the prices and volumes through its last day, and no later" do
    rescaled = described_class.apply("SPUN", rows)

    expect(closes(rescaled)).to eq([80, 100, 80, 81])
    expect(rescaled.first).to include(open: 80, high: 82, low: 78, volume: 500)
  end

  it "leaves another symbol's rows alone" do
    expect(described_class.apply("KEPT", rows)).to eq(rows)
  end

  context "with a source that has mended the jump itself" do
    let(:rows) { [bar(Date.new(2016, 7, 1), 78.0), bar(Date.new(2016, 7, 5), 80.0)] }

    it "rescales nothing" do
      expect(described_class.apply("SPUN", rows)).to eq(rows)
    end
  end

  it "rescales nothing a second time" do
    once = described_class.apply("SPUN", rows)

    expect(described_class.apply("SPUN", once)).to eq(once)
  end

  [["a jump half a percent off", 80.4, [80, 100, 80.4, 81]],
   ["a jump just over half a percent off", 80.41, [40, 50, 80.41, 81]]].each do |label, close, expected|
    context "with #{label}" do
      it "rescales accordingly" do
        rows[2] = bar(Date.new(2016, 7, 5), close)

        expect(closes(described_class.apply("SPUN", rows))).to eq(expected)
      end
    end
  end

  context "without the bar of the jump" do
    let(:rows) { [bar(Date.new(2016, 6, 30), 40.0), bar(Date.new(2016, 7, 1), 50.0)] }

    it "rescales nothing" do
      expect(described_class.apply("SPUN", rows)).to eq(rows)
    end
  end

  context "with a first day" do
    let(:rescale) do
      described_class.new(from: Date.new(2016, 7, 1), through: Date.new(2016, 7, 5), factor: 2.to_d,
                          volume_factor: 1.to_d, jump_on: Date.new(2016, 7, 1), jump: 1.25.to_d)
    end

    it "rescales from that day" do
      expect(closes(described_class.apply("SPUN", rows))).to eq([40, 100, 160, 81])
    end
  end

  describe "the rescaled bars file" do
    let(:registry) { described_class.load(Rails.root.join("config/symbols/rescaled_bars.yml")) }

    it "puts each jump on an edge of the bars it rescales, and gives them positive factors" do
      rescales = registry.values.flatten

      expect(rescales).to all(have_attributes(factor: be_positive, volume_factor: be_positive))
      expect(rescales.reject { |each| each.jump_on == each.from || each.jump_on > each.through }).to be_empty
    end

    it "corrects Danaher's spin-off of Fortive from the share its Form 8937 leaves it" do
      factor = (0.762705 * 1.319 / (1 - (24.56 / 68.7712))).round(6)

      expect(registry.fetch("DHR").sole).to have_attributes(through: Date.new(2016, 7, 1), factor: factor,
                                                            volume_factor: 1)
    end

    it "refuses a rescale that doesn't cite its source" do
      expect { described_class.from_attributes("SPUN", "through" => Date.current, "factor" => 2, "jump_on" => Date.current, "jump" => 2) }
        .to raise_error(ArgumentError, /source/)
    end
  end
end
