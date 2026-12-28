# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The pages to read next" do
  include TemplateBlocks

  let(:views) { Rails.root.glob("app/views/**/*.erb").select { it.read.include?('render layout: "shared/see_also"') } }

  it "come last on each page that has them" do
    followed = views.to_h { |view| [view.relative_path_from(Rails.root).to_s, after_the_block(view.read, layout: "shared/see_also")] }

    expect(followed.size).to be > 30
    expect(followed.compact_blank).to eq({})
  end
end
