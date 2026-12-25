# frozen_string_literal: true

require "rails_helper"

RSpec.describe "stylesheets:join rake task" do
  let(:folder) do
    production = Rails.root.join("config/environments/production.rb").read
    Rails.root.join(production[/assets\.paths << Rails\.root\.join\("(.+)"\)/, 1])
  end
  let(:apart) { Rails.application.assets.load_path.asset_paths_by_glob(Rails.root.join("app/assets/**/*.css").to_s) }

  let(:site) do
    assets = Rails.application.assets
    paths = [*Rails.application.config.assets.paths, folder]
    Propshaft::LoadPath.new(paths, compilers: assets.compilers, version: "1").find("site.css")
  end

  before do
    Rake::Task["stylesheets:join"].reenable
    Rake::Task["stylesheets:join"].invoke
  end

  after { folder.rmtree }

  it "keeps every stylesheet, in the order in which they load apart" do
    expect(site.content).to eq(apart.map { |name| Rails.application.assets.load_path.find(name).content }.join("\n"))
  end

  it "holds no rule that only works at the top of a file" do
    expect(site.content).not_to match(/@import|@charset|@namespace/)
  end

  it "closes each block and comment, which would swallow the next file", :aggregate_failures do
    apart.each do |name|
      css = Rails.application.assets.load_path.find(name).content
      bare = css.gsub(%r{/\*.*?\*/}m, "").gsub(/"[^"]*"/, "")

      expect(bare).not_to include("/*"), name
      expect(bare.count("{")).to eq(bare.count("}")), name
    end
  end

  it "runs before the assets are compiled" do
    expect(Rake::Task["assets:precompile"].prerequisites).to include("stylesheets:join")
  end
end
