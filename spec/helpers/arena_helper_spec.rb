# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaHelper do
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
