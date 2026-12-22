# frozen_string_literal: true

RSpec.shared_examples "a signal line oscillator" do |line|
  let(:outputs) { [line, :signal, :histogram] }
  let(:closes) { Array.new(120) { |i| 100.0 + (i * 0.2) + (8 * Math.sin(i / 5.0)) } }

  def bars(closes)
    closes.map { |close| Struct.new(:close).new(close) }
  end

  def split_run(closes, warmup_size)
    described_class.call(warmup_values: bars(closes.first(warmup_size)), asset_values: bars(closes.drop(warmup_size)))
  end

  def full_run_tail(closes, warmup_size)
    described_class.call(asset_values: bars(closes)).transform_values { |series| series.drop(warmup_size) }
  end

  [20, 25, 26, 34, 60].each do |warmup_size|
    context "with #{warmup_size} warmup bars" do
      it "returns every output as the full-history run from the first visible bar" do
        expect(split_run(closes, warmup_size)).to eq(full_run_tail(closes, warmup_size))
      end
    end
  end

  context "with 33 bars in all" do
    it "draws the line on the last bars but no signal or histogram" do
      result = split_run(closes.first(33), 28)

      expect(result[line]).to all(be_a(Float))
      expect(result[:signal] + result[:histogram]).to all(be_nil)
    end
  end

  context "with 34 bars in all" do
    it "gives the last visible bar its signal and histogram" do
      result = split_run(closes.first(34), 28)

      expect(result[:signal].last).to eq(full_run_tail(closes.first(34), 28)[:signal].last)
      expect(result.values_at(:signal, :histogram).map(&:last)).to all(be_a(Float))
    end
  end

  context "with 25 bars in all" do
    it "returns only blanks" do
      expect(split_run(closes.first(25), 20).values.flatten).to eq(Array.new(15))
    end
  end

  context "with 26 bars in all" do
    it "draws the line on the last bar only" do
      result = split_run(closes.first(26), 20)

      expect(result[line].compact.size).to eq(1)
      expect(result[line].last).to be_a(Float)
    end
  end

  context "with warmup bars and no visible bars" do
    it "returns empty series" do
      result = described_class.call(warmup_values: bars(closes), asset_values: [])

      expect(result.values_at(*outputs)).to eq([[], [], []])
    end
  end

  context "with decimal closes" do
    it "returns the same floats as float closes" do
      decimals = closes.map { |close| BigDecimal(close.round(4).to_s) }

      expect(split_run(decimals, 40)).to eq(split_run(decimals.map(&:to_f), 40))
    end
  end

  it "returns its outputs in order" do
    expect(split_run(closes, 40).keys).to eq(outputs)
  end
end
