# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500JoinsHelper do
  let(:line) { Sp500Joins::IndexPage::Line }
  let(:members) { line.new(count: 400, rose: 0.6, middle: 1.1, ahead: 0.48) }
  let(:before) { horizon(1.4, 1.11) }
  let(:after) { horizon(1.1, 1.15) }
  let(:alike) { line.new(count: 240, rose: 0.6, middle: 1.12, ahead: 0.46) }
  let(:explains) { :part }
  let(:chance) { :edge }
  let(:page) do
    instance_double(Sp500Joins::IndexPage, alike: alike, alike_explains: explains, alike_chance: chance,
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

  it "says the rise comes before, and what the stocks that had risen as much can tell", :aggregate_failures do
    expect(answer).to start_with("Most of the rise comes before. In the year before it joined, the middle one of 264 new")
    expect(answer).to include("rose 40%, against 11%", "it rose 10%, and 41% of the new members beat the index, against 48%")
    expect(answer).to end_with("as much in the year before, 46% beat it: part of the gap, not all of it. With this many " \
                               "companies, chance could account for most of what is left.")
  end

  {
    %i[all within] => "46% beat it: all of the gap. With this many companies, chance alone could account for the difference.",
    %i[none beyond] => "46% beat it: none of the gap. Chance alone is unlikely to account for what is left.",
    [nil, :edge] => "46% beat it. With this many companies, chance could account for most of the difference."
  }.each do |(share, reading), ending|
    context "with #{share.inspect} of the gap shared and a range #{reading}" do
      let(:explains) { share }
      let(:chance) { reading }

      it "says so by the rules set beforehand" do
        expect(answer).to end_with(ending)
      end
    end
  end

  context "with middle ones that fell" do
    let(:before) { horizon(0.8, 0.9) }
    let(:after) { horizon(0.9, 0.95) }

    it "says they fell, without a sign, and gives the index's fall its own" do
      expect(answer).to include("new members fell 20%, against −10% on average", "it fell 10%, and")
    end
  end

  context "with a year after that rose more than the year before" do
    let(:after) { horizon(1.5, 1.15) }

    it "leaves out that the rise comes before" do
      expect(answer).to start_with("In the year before it joined")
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

  describe "#sp500_join_lead" do
    def lead(stock)
      found = instance_double(Sp500Joins::ResultsService::Addition, symbol: "VEEV",
                                                                    so_far: Sp500Joins::ResultsService::Move.new(
                                                                      from: nil, to: nil, stock: stock, index: 1.0
                                                                    ))
      helper.sp500_join_lead(instance_double(Sp500Joins::IndexPage, name_of: "Veeva"), found)
    end

    it "says how far ahead or behind, in points without a sign", :aggregate_failures do
      expect(lead(1.3)).to eq("Veeva leads it by 30 points")
      expect(lead(0.53)).to eq("Veeva trails it by 47 points")
      expect(lead(0.99)).to eq("Veeva trails it by 1 point")
      expect(lead(0.996)).to eq("Veeva leads it by 0 points")
    end
  end

  describe "#sp500_join_class" do
    def text(ahead)
      latest = Sp500Joins::IndexPage::LatestClass.new(year: 2027, count: 3, ahead: ahead, best: nil, worst: nil)
      helper.sp500_join_class(latest, Date.new(2027, 3, 31))
    end

    it "counts those ahead of the index", :aggregate_failures do
      expect(text(0)).to include("3 are priced here, and none of them stands ahead of the index since")
      expect(text(1)).to include("3 are priced here, and 1 of them stands ahead of the index since")
      expect(text(2)).to include("3 are priced here, and 2 of them stand ahead of the index since")
    end

    it "counts them in French", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(text(0)).to include("3 sont suivies ici, et aucune d'entre elles n'est devant l'indice depuis")
        expect(text(1)).to include("3 sont suivies ici, et 1 d'entre elles est devant l'indice depuis")
        expect(text(2)).to include("3 sont suivies ici, et 2 d'entre elles sont devant l'indice depuis")
      end
    end
  end
end
