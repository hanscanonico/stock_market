# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::DrawnDays do
  def drawn(values) = described_class.new(values.map { |value| [value.to_f, 1] }) { |sum, size| sum / size }

  it "gives the range that holds 9 draws of the days' mean in 10, the same on every call" do
    expect(drawn([1.3, 2.9, 0.4, 5.1, 3.3, 2.2, 4.7]).range)
      .to match([be_within(1e-9).of(1.8571428571428572), be_within(1e-9).of(3.814285714285714)])
  end

  it "finds the side of zero the whole range is on" do
    expect([drawn([1, 2, 3, 4, 5, 6]).side, drawn([-1, -2, -3, -4, -5, -6]).side]).to eq(%i[above below])
  end

  it "tests each day left out against the others, not alone" do
    expect(drawn([3, 3, 3, 3, 3, -1, -1]).side).to eq(:above)
  end

  it "finds no side for a range that holds zero" do
    expect(drawn([2, 2, 2, 2, 2, 2, -9]).side).to eq(:unclear)
  end

  it "finds no side under six days" do
    expect(drawn([1, 2, 3, 4, 5]).side).to eq(:unclear)
  end

  it "finds no side once leaving one of the days out moves the range across zero" do
    expect(drawn([-5, 9, 10, -1, 11, 8])).to have_attributes(range: [1.0, 9.333333333333334], side: :unclear)
  end

  it "takes a range within a twentieth of zero as holding it", :aggregate_failures do
    expect([drawn([0.04] * 6).side, drawn([-0.04] * 6).side]).to eq(%i[unclear unclear])
    expect([drawn([0.06] * 6).side, drawn([-0.06] * 6).side]).to eq(%i[above below])
  end

  it "finds no side without a draw that has the figure" do
    expect(described_class.new([[1.0, 1]] * 6) { nil }.side).to eq(:unclear)
  end
end
