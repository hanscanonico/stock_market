# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The sections of a page of statistics" do
  include TemplateBlocks

  def templates_with(text) = Rails.root.glob("app/views/**/*.erb").select { it.read.include?(text) }
  def folders_with(text) = templates_with(text).map { it.dirname.basename.to_s }.uniq

  it "are all in the list at its top", :aggregate_failures do
    listed = folders_with('render layout: "shared/sections"')

    expect(listed.size).to be > 25
    expect(folders_with("<%= section_title ")).to match_array(listed)
    expect(folders_with("<h2") & listed).to be_empty
  end

  it "are in the block of that list, which a later one can't join" do
    followed = templates_with('render layout: "shared/sections"').to_h do |template|
      [template.relative_path_from(Rails.root).to_s, after_the_block(template.read, layout: "shared/sections")]
    end

    expect(followed.compact_blank).to eq({})
  end
end
