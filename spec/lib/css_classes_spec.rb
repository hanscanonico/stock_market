# frozen_string_literal: true

require "rails_helper"

# A class no stylesheet knows fails silently: ".card" was on 16 elements for months without a style.
RSpec.describe "CSS classes" do
  # Only there for the specs to find an element.
  let(:hooks) { %w[about-corrections asset-block-body asset-blocks asset-fate asset-price-local asset-price-rate pane-name pane-remove-btn] }

  let(:defined_classes) do
    Rails.root.glob("app/assets/stylesheets/*.css").flat_map do |file|
      file.read.gsub(%r{/\*.*?\*/}m, "").scan(/\.((?:[a-z_-]|\\.)(?:[\w-]|\\.)*)/i).flatten.map { |name| name.delete("\\") }
    end
  end

  let(:files_by_class) do
    Rails.root.glob("app/{views,helpers}/**/*.{erb,rb}").each_with_object({}) do |file, found|
      literal_classes(file.read).each { |name| (found[name] ||= []) << file.basename.to_s }
    end
  end

  # The names written out in full: one that is built from a value can't be checked here.
  def literal_classes(source)
    values = source.scan(/\bclass(?:=|: ?)"((?:[^"<#]|<%.*?%>|\#\{.*?\})*)"/m).flatten
    values.flat_map { |value| value.gsub(/\S*(?:<%.*?%>|\#\{.*?\})\S*/m, " ").split }.uniq
  end

  it "have a style for each one that a page uses", :aggregate_failures do
    expect(files_by_class).to include("card", "btn", *hooks)
    expect(files_by_class.except(*defined_classes, *hooks)).to be_empty
  end
end
