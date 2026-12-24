# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaHelper do
  describe "#arena_late_starts" do
    it "gives a range, or a single amount if every start ended with the same one", :aggregate_failures do
      expect(helper.arena_late_starts(low: 90_000, high: 130_000, days: 20)).to include("between $90,000 and $130,000")
      expect(helper.arena_late_starts(low: 64_655.1, high: 64_655.3, days: 20))
        .to eq("Started up to 20 days later, the same rules ended with $64,655 every time.")
    end
  end

  describe "#arena_rulebook_sentences" do
    let(:rule) { { "indicator_kind" => "rsi", "period" => 14, "comparator" => "is_below", "threshold" => 30 } }

    def sentences(**limits)
      helper.arena_rulebook_sentences(Arena::Rulebook.build("buy" => [rule], **limits.stringify_keys))
    end

    it "says at what loss and gain it sells, next to the default exit or in place of it", :aggregate_failures do
      default = "Sells when a buy rule stops being true"
      expect(sentences).to include(default).and have_attributes(size: 4)
      expect(sentences(stop_loss: 7.5)).to include(default, "Sells at the first close 7.5% or more below the price paid")
      expect(sentences(take_profit: 1000)).to include("Sells at the first close 1,000% or more above the price paid")
      expect(sentences(take_profit: 20)).not_to include(default)
      expect(sentences(stop_loss: 10, take_profit: 20))
        .to include("Sells at the first close at least 10% below or 20% above the price paid")
    end

    it "says apart that a trailing stop follows the peak" do
      expect(sentences(stop_loss: 10, trailing_stop: 12.5).last(3).first(2))
        .to eq(["Sells at the first close 10% or more below the price paid",
                "Sells at the first close 12.5% or more below its peak, the highest close since it was bought"])
    end
  end

  describe "#arena_return_class" do
    it "colours what the reader sees, so a value shown as zero has no colour" do
      expect([1, -1, -0.001, nil].map { |value| helper.arena_return_class(value) })
        .to eq(["text-success", "text-error", "", ""])
    end
  end

  describe "#whole_words" do
    it "keeps each hyphenated word on one line, and escapes the rest" do
      expect(helper.whole_words("L'IA peut-elle battre le S&P ? Gagne-t-elle ?"))
        .to eq('L&#39;IA <span class="nowrap">peut-elle</span> battre le S&amp;P ? <span class="nowrap">Gagne-t-elle</span> ?')
    end

    it "leaves a title without a hyphen as it is" do
      expect(helper.whole_words("Can a strategy beat the S&P 500?")).to eq("Can a strategy beat the S&amp;P 500?")
    end
  end
end
