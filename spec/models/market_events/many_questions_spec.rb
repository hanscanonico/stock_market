# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::ManyQuestions do
  let(:days) { [true, false] * 50 }
  # Six days of a hundred, half of them higher, are all higher or all lower C(50, 6) / C(100, 6) of the time each.
  let(:one) { 2 * 15_890_700 / 1_192_052_400.0 * 100 }

  def share(sizes, any: 50.0)
    described_class.new(rises: { month: days, year: days }, any: { month: any, year: any }, sizes: sizes)
                   .share(Random.new(1))
  end

  it "tells for each close whether the close so many sessions on was higher" do
    expect(described_class.rises([1, 2, 1, 3, 3], { month: 1, year: 2 }))
      .to eq(month: [true, false, true], year: [false, true, true])
  end

  it "counts a question for each kind and horizon" do
    expect(described_class.new(rises: {}, any: {}, sizes: [{ month: 6, year: 6 }, { month: 6 }]).count).to eq(3)
  end

  it "finds how often one question alone lands on a count rare by the binomial odds" do
    expect(share([{ month: 6 }])).to be_within(0.5).of(one)
  end

  it "adds the questions of another kind as drawn apart" do
    expect(share([{ month: 6 }, { month: 6 }])).to be_within(0.7).of(100 * (1 - ((1 - (one / 100))**2)))
  end

  it "draws the same days for the horizons of one kind, so questions on them move together" do
    expect(share([{ month: 6, year: 6 }])).to be_within(0.5).of(one)
  end

  it "calls rare only a count as far out as Chance's line: five of five higher is 3.1% by the odds" do
    expect(share([{ month: 5 }])).to eq(0)
  end

  it "draws as many days as the largest question of a kind asks, and no fewer" do
    expect(share([{ month: 6, year: 3 }])).to be_within(0.5).of(one)
  end

  it "calls rare a count just inside the line: none of five higher, at 2.498% by the odds of 52.19% rises" do
    expect(share([{ month: 5 }], any: 52.19)).to be_within(0.5).of(2_118_760 / 75_287_520.0 * 100)
  end

  it "weighs each count by the ways of picking it: one of seven higher is 6.25% by the odds, not rare" do
    expect(share([{ month: 7 }])).to be_within(0.4).of(2 * 99_884_400 / 16_007_560_800.0 * 100)
  end
end
