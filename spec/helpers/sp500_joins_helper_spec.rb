# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500JoinsHelper do
  let(:line) { Sp500Joins::IndexPage::Line }
  let(:members) { line.new(count: 400, rose: 0.6, middle: 1.1, ahead: 0.48) }
  let(:before) { horizon(1.4, 1.11) }
  let(:after) { horizon(1.1, 1.15) }
  let(:alike) { line.new(count: 240, rose: 0.6, middle: 1.12, ahead: 0.46) }
  let(:close) { true }
  let(:page) do
    instance_double(Sp500Joins::IndexPage, alike: alike, alike_close?: close,
                                           horizon_of: nil).tap do |page|
      allow(page).to receive(:horizon_of).with(:before).and_return(before)
      allow(page).to receive(:horizon_of).with(Sp500Joins::IndexPage::ANSWER).and_return(after)
    end
  end

  def horizon(middle, index)
    Sp500Joins::IndexPage::Horizon.new(key: nil, moves: [], line: line.new(count: 264, rose: 0.8, middle: middle, ahead: 0.41),
                                       index: index, earlier: members, days: 190)
  end

  def answer = strip_tags(helper.sp500_join_answer(page))

  it "says the rise comes before, and that stocks that had risen as much did nearly the same", :aggregate_failures do
    expect(answer).to start_with("Most of the rise comes before. In the year before it joined, the middle one of 264 new")
    expect(answer).to include("rose +40%, against +11%", "it rose +10%, and 41% of the new members beat the index, against 48%")
    expect(answer).to end_with("had risen about as much in the year before did nearly the same: 46% of them beat the index.")
  end

  context "with a year after that rose more than the year before" do
    let(:after) { horizon(1.5, 1.15) }

    it "leaves out that the rise comes before" do
      expect(answer).to start_with("In the year before it joined")
    end
  end

  context "with the members that had risen as much too far ahead for chance" do
    let(:close) { false }

    it "says the new members did less well even beside them" do
      expect(answer).to end_with("46% of which beat the index, the new members did less well.")
    end
  end

  context "without members that had risen as much" do
    let(:alike) { nil }

    it "stops at the members already in" do
      expect(answer).to end_with("against 48% of the members already in over the same days.")
    end
  end

  context "without a year after" do
    let(:after) { nil }

    it "says there is too little to count" do
      expect(answer).to eq(I18n.t("sp500_joins.answer.none"))
    end
  end

  it "gives a distance in points without a sign" do
    expect(helper.sp500_join_distance(372.4)).to eq("372")
  end
end
