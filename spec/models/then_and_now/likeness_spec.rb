# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNow::Likeness do
  let(:path) { [100.0, 104, 101, 109, 115, 112, 120] }

  it "is 1 for the same shape, whatever the size of the move", :aggregate_failures do
    expect(described_class.of(path, path)).to be_within(1e-9).of(1)
    expect(described_class.of(path.map { 10 + (it * 3) }, path)).to be_within(1e-9).of(1)
  end

  it "is -1 for the opposite shape" do
    expect(described_class.of(path.map { 300 - it }, path)).to be_within(1e-9).of(-1)
  end

  it "is the correlation of the two runs" do
    expect(described_class.of([1.0, 2, 3, 5], [2.0, 1, 4, 3])).to be_within(1e-9).of(0.5291502622129182)
  end

  it "has none for a run that never moves", :aggregate_failures do
    expect(described_class.of([5.0, 5, 5], [1.0, 2, 3])).to be_nil
    expect(described_class.of([1.0, 2, 3], [5.0, 5, 5])).to be_nil
  end

  it "reads the run from where it is told" do
    closes = [50.0, 7, *path, 3]

    expect(described_class.against(described_class.normalized(path), closes, from: 2)).to be_within(1e-9).of(1)
  end
end
