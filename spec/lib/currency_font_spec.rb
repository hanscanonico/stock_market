# frozen_string_literal: true

require "rails_helper"

# A page downloads each font file that holds one of its characters, those of a closed menu included.
RSpec.describe "Fonts of the menu of currencies" do
  let(:faces) do
    css = Rails.root.join("app/assets/stylesheets/fonts.css").read
    css.scan(/@font-face \{(.*?)\}/m).flatten.map { |face| face.scan(/([\w-]+):\s*([^;]+);/).to_h }
       .select { |face| face["font-family"] == '"Inter"' }
  end

  def files_for(character)
    faces.select { |face| ranges(face).any? { |range| range.cover?(character.ord) } }.map { |face| face["src"][/[\w-]+\.woff2/] }
  end

  def ranges(face)
    face["unicode-range"].scan(/U\+(\h+)(?:-(\h+))?/).map { |first, last| first.hex..(last || first).hex }
  end

  it "takes every sign from one of the small files" do
    files = ApplicationHelper::CURRENCY_UNITS.values.join.chars.uniq.index_with { |character| files_for(character) }

    expect(files.values).to all(eq(["inter-latin.woff2"]).or(eq(["inter-currencies.woff2"])))
    expect(files.values_at("$", "₹", "₩", "ł").flatten).to eq(%w[inter-latin.woff2] + (["inter-currencies.woff2"] * 3))
  end

  it "keeps the file of the rare signs small" do
    expect(Rails.root.join("app/assets/fonts/inter-currencies.woff2").size).to be < 10.kilobytes
  end
end
