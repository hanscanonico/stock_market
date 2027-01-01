# frozen_string_literal: true

require "rails_helper"

RSpec.describe SharePictures::DrawService do
  # The characters kept in vendor/fonts: docs/adr/0070-share-pictures.md gives the command.
  font_ranges = [0x20..0x7E, 0xA0..0x24F, 0x2000..0x206F, 0x20A0..0x20C0, 0x2122..0x2122, 0x2190..0x2193, 0x2212..0x2212, 0x2248..0x2248, 0x2260..0x2260, 0x2264..0x2265]

  let(:line) { SharePictures::Card::Line.new(points: [[Date.new(2025, 12, 22), 100.0], [Date.new(2026, 12, 22), 80.0]], color: "#A93226") }
  let(:chart) { SharePictures::Card::Chart.new(lines: [line], baseline: 100.0, log: false, from: "Dec 22, 2025", to: "Dec 22, 2026") }
  let(:figure) { SharePictures::Card::Figure.new(label: "Sur un an", value: "−20,0\u00a0%", tone: "negative", color: "#A93226") }

  def pixels(png) = Vips::Image.new_from_buffer(png, "")

  it "draws a PNG of 1200 by 630 that escapes every word it is given", :aggregate_failures do
    card = SharePictures::Card.new(title: "<b>AT&T</b> \"quoted\" l'œuvre", dates: "Clôture du 22 décembre 2026",
                                   subtitle: "</span><span foreground='red'>", figures: [figure, figure], chart: chart)
    picture = pixels(described_class.call(card))

    expect([picture.width, picture.height]).to eq([1200, 630])
  end

  it "keeps a long sentence above the part of the picture that X covers with the page's title" do
    card = SharePictures::Card.new(title: "What happened next?", dates: "Dec 22, 2026", sentence: "On 57 separate occasions " * 80)
    covered = pixels(described_class.call(card)).crop(0, described_class::TEXT_FLOOR, 1200, 630 - described_class::TEXT_FLOOR)

    expect((covered - SharePictures::Palette[:paper].delete("#").scan(/../).map(&:hex)).abs.max).to be < 3
  end

  it "draws a line on a logarithmic scale too" do
    card = SharePictures::Card.new(title: "Test", dates: "2025", chart: chart.with(log: true))

    expect(pixels(described_class.call(card)).width).to eq(1200)
  end

  it "leaves no font setting behind for a browser started later" do
    SharePictures::Fonts.load

    expect(ENV.values_at("FONTCONFIG_FILE", "PANGOCAIRO_BACKEND")).to eq([nil, nil])
  end

  it "draws with each of our fonts, never one the system puts in their place" do
    expect(SharePictures::Fonts.wrong).to be_empty
  end

  it "has a glyph for every character of our names and copy" do
    text = Rails.root.glob("config/{symbols,locales}/*.yml").map(&:read).join
    missing = text.each_char.to_set.reject { |char| char.ord < 0x20 || font_ranges.any? { it.cover?(char.ord) } }

    expect(missing).to be_empty
  end
end
