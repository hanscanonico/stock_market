# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExamplesPage do
  def winners_line(*values)
    Arena::RuleTemplate.all.zip(values).each do |template, value|
      create(:arena_backtest, :example, example_key: template.key, final_value: value) if value
    end
    described_class.build.winners_line
  end

  it "says how many strategies beat holding" do
    expect(winners_line(112_000, 98_000, 98_000)).to eq("Only 1 of 3 beat simply holding.")
  end

  it "has words for none and for all of them", :aggregate_failures do
    expect(winners_line(98_000, 98_000)).to eq("None of the 2 beat simply holding.")
    I18n.with_locale(:fr) do
      expect(described_class.build.winners_line).to eq("Aucune des 2 n'a fait mieux que simplement conserver.")
    end

    Arena::Backtest.examples.delete_all
    expect(winners_line(112_000, 112_000)).to eq("All 2 beat simply holding.")
  end

  it "compares nothing while there is a single result" do
    expect(winners_line(98_000)).to be_nil
  end
end
