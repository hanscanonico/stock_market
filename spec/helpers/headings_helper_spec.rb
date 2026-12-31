# frozen_string_literal: true

require "rails_helper"

RSpec.describe HeadingsHelper do
  def whole(html) = helper.whole_index_names(ActiveSupport::SafeBuffer.new(html))

  it "holds the names of indexes together in headings, and leaves other texts and attributes alone", :aggregate_failures do
    expect(whole("<h1 class=\"a\">The S&amp;P 500\nand the CAC 40</h1><p>The S&amp;P 500</p>"))
      .to eq("<h1 class=\"a\">The <span class=\"nowrap\">S&amp;P 500</span>\nand the <span class=\"nowrap\">CAC 40</span></h1><p>The S&amp;P 500</p>")
    expect(whole('<h2><a title="CAC 40" href="/x">Nasdaq 100</a></h2>'))
      .to eq('<h2><a title="CAC 40" href="/x"><span class="nowrap">Nasdaq 100</span></a></h2>')
  end

  it "stays safe to show, with what was escaped still escaped", :aggregate_failures do
    page = whole("<h1>&lt;b&gt; CAC 40</h1>")

    expect(page).to be_html_safe
    expect(page).to eq('<h1>&lt;b&gt; <span class="nowrap">CAC 40</span></h1>')
  end
end
