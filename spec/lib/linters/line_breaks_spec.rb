# frozen_string_literal: true

require "rails_helper"
require_relative "../../../lib/linters/line_breaks"

RSpec.describe Linters::LineBreaks do
  def broken(source, lines: 1..source.lines.size) = described_class.call(source, lines).map(&:source)

  it "moves a boundary, and turns a comparison, a list check or an end of a list around" do
    { "a > b" => "a >= b", "a <= b" => "a < b", "a == b" => "a != b", "a.any?" => "a.none?", "a.max" => "a.min",
      "a.first" => "a.last" }.each { |source, expected| expect(broken(source)).to eq([expected]) }
  end

  it "turns conditions around" do
    expect(broken("b if a")).to eq(["b if !(a)"])
    expect(broken("a ? b : c")).to eq(["!(a) ? b : c"])
    expect(broken("a && b")).to eq(["a || b"])
    expect(broken("b unless a || c")).to contain_exactly("b unless !(a || c)", "b unless a && c")
  end

  it "adds one to a whole number" do
    expect(broken("a[20]")).to eq(["a[21]"])
  end

  it "drops each statement of a method but its answer" do
    expect(broken("def a\n  b\n  c\n  d\nend")).to eq(["def a\n  nil\n  c\n  d\nend", "def a\n  b\n  nil\n  d\nend"])
  end

  it "leaves the statements of a method that rescues, or has one only" do
    expect(broken("def a\n  b\n  c\nrescue\n  d\nend")).to be_empty
    expect(broken("def a = b")).to be_empty
  end

  it "names the first line of what it changed" do
    expect(described_class.call("b if a(\n  c\n)", [1]).sole).to have_attributes(from: "a(", to: "!(a(")
  end

  it "breaks the given lines only, and names what it changed", :aggregate_failures do
    breaks = described_class.call("a > b\nc > d\n", [2])

    expect(breaks.map(&:source)).to eq(["a > b\nc >= d\n"])
    expect(breaks.sole).to have_attributes(line: 2, from: ">", to: ">=")
  end

  it "keeps the accents before a break" do
    expect(broken("\"é\" if a")).to eq(["\"é\" if !(a)"])
  end
end
