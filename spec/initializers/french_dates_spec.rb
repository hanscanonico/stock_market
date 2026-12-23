# frozen_string_literal: true

require "rails_helper"

RSpec.describe "French dates" do
  def written(date, locale: :fr, format: :session) = I18n.l(date, format: format, locale: locale)

  def strings(node) = node.is_a?(Hash) ? node.values.flat_map { |child| strings(child) } : [node].grep(String)

  it "writes the first of a month as an ordinal", :aggregate_failures do
    expect(written(Date.new(1990, 3, 1))).to eq("1er mars 1990")
    expect(written(Time.utc(1990, 3, 1, 12), format: "%-d %B")).to eq("1er mars")
    expect(written(Date.new(1994, 7, 1), format: "%-d %b %Y")).to eq("1er juil. 1994")
  end

  it "does so in every format of the French locale files with a day and the name of a month", :aggregate_failures do
    formats = strings(I18n.t(".", locale: :fr)).grep(/%-?[de]\b.*%\^?[Bb]/)

    expect(formats).to include("%-d %B %Y", "%-d\u00A0%b")
    formats.each { |format| expect(written(Date.new(2012, 6, 1), format: format)).to match(/\b1er[[:space:]]juin/) }
  end

  it "leaves the other days, dates in figures and month names alone", :aggregate_failures do
    expect(written(Date.new(1990, 3, 11))).to eq("11 mars 1990")
    expect(written(Date.new(1990, 3, 1), format: :default)).to eq("01/03/1990")
    expect(written(Date.new(1990, 3, 1), format: "%-d/%m")).to eq("1/03")
    expect(written(Date.new(1990, 3, 1), format: "%-d %m %Y")).to eq("1 03 1990")
    expect(written(Date.new(1990, 3, 1), format: "%B %Y")).to eq("mars 1990")
  end

  it "leaves English dates alone" do
    expect(written(Date.new(1990, 3, 1), locale: :en)).to eq("Mar 1, 1990")
  end
end
