# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Introductions of pages" do
  # A date or a note under a title is no introduction, and these texts are named after what they are.
  let(:introduction) { /<p([^>]*)>\s*<%= (?:intro|t\("[^"]*\.(?:intro|dek)"[^%]*) %>/ }

  let(:after_titles) do
    Rails.root.glob("app/views/**/*.erb").to_h do |file|
      [file.relative_path_from(Rails.root).to_s, file.read[%r{</h1>\s*#{introduction}}, 1]]
    end.compact
  end

  it "have one look", :aggregate_failures do
    expect(after_titles.size).to be > 40
    expect(after_titles.reject { |_file, attributes| attributes.include?("page-lead") }).to eq({})
  end
end
