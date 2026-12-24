# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Dark colors" do
  def declarations(file, opening)
    css = Rails.root.join("app/assets/stylesheets", file).read
    css[/#{Regexp.escape(opening)}(.*?)\}/m, 1].scan(/--([\w-]+):\s*([^;]+);/).to_h
  end

  let(:light) { declarations("00-tokens-brand.css", ":root {").merge(declarations("app-tokens.css", ":root {")) }
  let(:dark) { declarations("dark-mode.css", ':root[data-theme="dark"] {') }

  # The footer's own, on ink in both versions.
  let(:shared) { %w[accent-on-dark ink-on-dark-muted] }

  def contrast(text, surface)
    ColorContrast.ratio(*[text, surface].map { |name| dark.fetch(name).delete("#").scan(/../).map(&:hex) })
  end

  it "replace every color of the light version, and nothing else" do
    colors = light.select { |_name, value| value.match?(/\A(#|rgba?\()/) }.keys

    expect(dark.keys).to match_array(colors - shared)
  end

  %w[ink ink-secondary ink-muted ink-faint].product(%w[paper paper-soft paper-warm paper-sunken]).each do |text, surface|
    it "keep #{text} readable on #{surface}" do
      expect(contrast(text, surface)).to be >= ColorContrast::AA_TEXT
    end
  end

  surfaces = %w[paper paper-soft paper-warm]

  %w[emerald-500 positive negative premium info].each do |color|
    it "keep #{color} readable as a text and under one", :aggregate_failures do
      surfaces.each { |surface| expect(contrast(color, surface)).to be >= ColorContrast::AA_TEXT }
      expect(contrast("paper", color)).to be >= ColorContrast::AA_TEXT
    end
  end

  %w[positive negative premium info].each do |color|
    it "keep #{color}-strong readable on its tint" do
      expect(contrast("#{color}-strong", "#{color}-tint")).to be >= ColorContrast::AA_TEXT
    end
  end
end
