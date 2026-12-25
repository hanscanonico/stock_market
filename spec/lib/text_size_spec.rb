# frozen_string_literal: true

require "rails_helper"

# A size in pixels ignores the text size that readers choose in their browser.
RSpec.describe "Sizes in the stylesheets" do
  def lines(pattern)
    files = Rails.root.glob("{app/assets/stylesheets/*.css,public/*.html}").reject { it.basename.to_s == "tom-select.min.css" }
    files.flat_map { |path| path.readlines.grep(pattern).map { |line| "#{path.basename}: #{line.strip}" } }
  end

  it "gives no font size in pixels" do
    expect(lines(/font-size[\w-]*:[^;]*\dpx/)).to be_empty
  end

  it "gives the header the room of a larger text" do
    expect(lines(/--(navbar|search-field)-height[\w-]*:[^;]*\dpx/)).to be_empty
  end

  it "folds the layout at widths in em, which follow the size of the text" do
    expect(lines(/@media[^{]*\dpx/)).to be_empty
  end

  # 48em and 48.0625em are neighbours at 16 pixels only: "width > 48em" leaves no width between two layouts.
  it "leaves no width between two layouts" do
    expect(lines(/@media[^{]*\.\d{3,}em/)).to be_empty
  end
end
