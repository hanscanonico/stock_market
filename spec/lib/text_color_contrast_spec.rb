# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Text color tokens" do
  let(:tokens) do
    css = Rails.root.join("app/assets/stylesheets/00-tokens-brand.css").read
    css.scan(/--([\w-]+):\s*#(\h{6});/).to_h.transform_values { |hex| hex.scan(/../).map(&:hex) }
  end

  def contrast(text, surface) = ColorContrast.ratio(tokens.fetch(text), tokens.fetch(surface))

  %w[ink-muted ink-faint].product(%w[paper paper-soft paper-warm paper-sunken]).each do |text, surface|
    it "keeps #{text} readable on #{surface}" do
      expect(contrast(text, surface)).to be >= ColorContrast::AA_TEXT
    end
  end

  it "keeps quiet text readable on the dark footer" do
    expect(contrast("ink-on-dark-muted", "ink")).to be >= ColorContrast::AA_TEXT
  end
end
