# frozen_string_literal: true

require "rails_helper"

RSpec.describe "config/symbols/checked_jumps.yml" do
  let(:days) do
    YAML.load_file(Rails.root.join("config/symbols/checked_jumps.yml"), permitted_classes: [Date], aliases: true)
        .flat_map { |symbol, verdicts| verdicts.map { |date, verdict| [symbol, date, verdict] } }
  end

  def corrected?(symbol, date)
    BarRescale::REGISTRY.fetch(symbol, []).any? { |rescale| rescale.jump_on == date } ||
      SymbolsNames::MisfiledBars.include?(symbol, date)
  end

  it "has each corrected day undone by a rescale or a misfiled range" do
    corrected = days.select { |_, _, verdict| verdict == "corrected" }

    expect(corrected.reject { |symbol, date, _| corrected?(symbol, date) }).to be_empty
  end

  it "cites a document for each real day and says what is missing for each open one" do
    others = days.reject { |_, _, verdict| verdict == "corrected" }

    expect(others).to all(satisfy { |_, _, verdict| verdict.keys.sole.in?(%w[real open]) })
    expect(others.select { |_, _, verdict| verdict.key?("real") }.map { |*, verdict| verdict["real"] })
      .to all(start_with("https://"))
  end
end
