# frozen_string_literal: true

require "rails_helper"

# application.css keeps the lines of a paragraph short, which would cut a row or a box before the edge of its neighbours.
RSpec.describe "Paragraphs laid out by a class" do
  let(:css) { Rails.root.glob("app/assets/stylesheets/*.css").sum("", &:read) }
  let(:paragraphs) { Rails.root.glob("app/views/**/*.erb").flat_map { it.read.scan(/<p [^>]*class="([^"]*)/) }.map { it.first.scan(/[\w-]+/) } }
  let(:left_out) { css[/main p:not\(([^)]*)\)/, 1].scan(/[\w-]+/) }
  let(:out_of_reach) { %w[footer-copyright visually-hidden] }

  def laid_out?(name)
    css.scan(/^\.#{name}(?:,[^{]*)? \{([^}]*)\}/).join.match?(/display: (?:flex|grid)|position: absolute|border|background|text-align: (?:center|right)/)
  end

  it "are left out of the rule for texts to read" do
    rows = paragraphs.select { |names| names.any? { laid_out?(it) } }

    expect(rows.reject { |names| names.intersect?(left_out + out_of_reach) }).to eq([])
  end
end
