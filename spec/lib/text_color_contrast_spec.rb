# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Text color tokens" do
  def tokens_of(file)
    css = Rails.root.join("app/assets/stylesheets/#{file}").read
    css.scan(/--([\w-]+):\s*#(\h{6});/).to_h.transform_values { |hex| hex.scan(/../).map(&:hex) }
  end

  def contrast(text, surface) = ColorContrast.ratio(tokens.fetch(text), tokens.fetch(surface))

  shared_examples "readable text" do
    %w[ink-muted ink-faint].product(%w[paper paper-soft paper-warm paper-sunken]).each do |text, surface|
      it "keeps #{text} readable on #{surface}" do
        expect(contrast(text, surface)).to be >= ColorContrast::AA_TEXT
      end
    end

    %w[positive negative premium info].each do |color|
      it "keeps #{color}-strong readable on its tint and on the page", :aggregate_failures do
        ["#{color}-tint", "paper", "paper-soft"].each do |surface|
          expect(contrast("#{color}-strong", surface)).to be >= ColorContrast::AA_TEXT, surface
        end
      end
    end

    it "keeps the words of the amber button readable, pressed too", :aggregate_failures do
      %w[premium-strong premium-pressed].each { |surface| expect(contrast("paper", surface)).to be >= ColorContrast::AA_TEXT, surface }
    end

    it "keeps ink-faint quieter than ink-muted" do
      expect(contrast("ink-faint", "paper")).to be < contrast("ink-muted", "paper")
    end
  end

  context "with the light version" do
    let(:tokens) { tokens_of("00-tokens-brand.css") }

    it_behaves_like "readable text"
  end

  context "with the dark version" do
    let(:tokens) { tokens_of("00-tokens-brand.css").merge(tokens_of("dark-mode.css")) }

    it_behaves_like "readable text"
  end
end
