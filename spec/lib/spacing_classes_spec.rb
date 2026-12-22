# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Spacing classes" do
  let(:defined_classes) do
    Rails.root.glob("app/assets/stylesheets/*.css").flat_map { |file| file.read.scan(/\.((?:gap|[mp][trblxy]?)-\d+)\b/).flatten }
  end

  let(:files_by_class) do
    Rails.root.glob("app/{views,helpers}/**/*.{erb,rb}").each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |file, found|
      file.read.scan(/(?<![\w-])(?:gap|[mp][trblxy]?)-\d+(?![\w-])/).uniq.each { |name| found[name] << file.basename.to_s }
    end
  end

  it "has a style for each one that a page uses", :aggregate_failures do
    expect(files_by_class).to include("mt-6", "gap-4")
    expect(files_by_class.except(*defined_classes)).to be_empty
  end
end
